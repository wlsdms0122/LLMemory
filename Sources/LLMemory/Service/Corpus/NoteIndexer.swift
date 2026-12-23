//
//  NoteIndexer.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Projects a note file into the database: its row, and everything derived from its frontmatter and body.
struct NoteIndexer: Sendable {
    // MARK: - Property
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    private let sectionEdit = SectionEdit()
    private let sourceBaseline = SourceBaseline()
    
    // MARK: - Initializer
    // MARK: - Public
    /// Projects a file that an operation wrote. Tags written as an alias are rewritten in the file first. Returns the id
    /// the file is addressed by.
    @discardableResult
    func reindex(_ db: StoreTransaction, _ brain: BrainContext, file: URL) throws -> String {
        var contents = try noteFile.contents(of: file)
        var (document, body) = try frontmatter.parse(String(decoding: contents, as: UTF8.self))
        let tags = try canonicalTags(db, document.tags)
        
        if tags != document.tags {
            document.tags = tags
            contents = Data((try frontmatter.dump(document) + body).utf8)
            
            try contents.write(to: file, options: .atomic)
        }
        
        return try index(
            db,
            brain,
            file: file,
            reading: NoteReading(document: document, body: body, faults: []),
            contentHash: noteFile.contentHash(contents),
            now: Int(Date().timeIntervalSince1970)
        )
    }
    
    /// Projects a file that was already read. The id comes from where the file is, never from its frontmatter.
    @discardableResult
    func index(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        file: URL,
        reading: NoteReading,
        contentHash: String,
        now: Int
    ) throws -> String {
        let noteId = try brain.requireNoteId(of: file)
        let document = reading.document
        let body = reading.body
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        let editedAt = Int((attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
        
        try UpsertNoteRowOperation(
            note: NoteRow(
                id: noteId,
                title: document.title,
                summary: document.summary,
                priority: document.priority,
                stale: document.stale,
                template: document.template.flatMap { value in value.isEmpty ? nil : value },
                locked: document.locked,
                seed: document.seed,
                editedAt: editedAt,
                wordCount: sectionEdit.wordCount(body),
                sectionCount: sectionEdit.sectionCount(body),
                contentHash: contentHash
            )
        )
            .execute(db)
        
        // What the sources looked like is in no file, so a slip in the line that names them does not take it away.
        if !reading.isMalformed("source") {
            try sourceBaseline.follow(db, noteId: noteId, paths: document.source)
        }
        
        try ReplaceNoteTagsOperation(noteId: noteId, tags: document.tags, now: now).execute(db)
        try ReplaceNoteExtraOperation(noteId: noteId, extra: document.extra).execute(db)
        try ReplaceNoteActionsOperation(noteId: noteId, actions: document.governs).execute(db)
        try ReconcileNoteEntitiesOperation(entities: document.entities ?? [], noteId: noteId, now: now).execute(db)
        try indexText(db, noteId: noteId, title: document.title, summary: document.summary, body: body)
        try RefreshReferenceLinksOperation(
            nid: noteId,
            markers: noteFile.citations(in: body).subtracting([noteId]),
            now: now
        )
            .execute(db)
        
        return noteId
    }
    
    /// Rewrites only the note's search index rows.
    func indexText(
        _ db: StoreTransaction,
        noteId: String,
        title: String,
        summary: String,
        body: String
    ) throws {
        try ReindexNoteFTSOperation(
            noteId: noteId,
            title: title,
            summary: summary,
            body: body,
            sections: sectionEdit.sectionRows(body).rows.map { row in (path: row.path, text: row.text) }
        )
            .execute(db)
    }
    
    // MARK: - Private
    private func canonicalTags(_ db: StoreTransaction, _ tags: [String]) throws -> [String] {
        var seen = Set<String>()
        
        return try tags
            .map { tag in try CanonicalizeTagOperation(tag: tag).execute(db) }
            .filter { tag in seen.insert(tag).inserted }
    }
}
