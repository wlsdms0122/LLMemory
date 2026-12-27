//
//  CitationRewriter.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// Rewrites citations when a note is re-addressed. A citation resolves by exact match, so any left on the old name
/// would dangle. This edits note files, so it is not an operation. It asks the database only which notes cite the old
/// name.
struct CitationRewriter {
    // MARK: - Property
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    private let noteIndexer = NoteIndexer()
    
    // MARK: - Initializer
    // MARK: - Public
    /// The notes whose text was changed. Not best-effort: with no alias table,
    /// a citation this loop fails to rewrite is a reference that breaks, so an
    /// unreadable citer fails the whole re-addressing instead.
    @discardableResult
    func rewrite(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        from: String,
        to: String,
        at now: Int
    ) throws -> [String] {
        guard from != to else { return [] }
        
        let citers = try FetchCitingNoteIdsOperation(marker: from).execute(db)
        var rewritten: [String] = []
        
        for citer in citers where citer != to {
            let file = brain.layout.file(forId: citer)
            let (document, body) = try noteFile.parse(at: file)
            let updated = noteFile.rewritingCitations(in: body, from: from, to: to)
            
            guard updated != body else { continue }
            
            try brain.layout.writer.write(frontmatter.dump(document) + updated, to: file)
            try noteIndexer.reindex(db, brain, file: file, change: .renaming, at: now)
            rewritten.append(citer)
        }
        
        return rewritten
    }
    
    // MARK: - Private
}
