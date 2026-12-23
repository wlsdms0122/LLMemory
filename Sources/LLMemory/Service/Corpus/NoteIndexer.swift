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
    /// Reads the file and projects it. Tags written as an alias are rewritten in the file first. Returns the id the
    /// file is addressed by.
    @discardableResult
    func reindex(_ db: StoreTransaction, _ brain: BrainContext, file: URL) throws -> String {
        var text = try String(contentsOf: file, encoding: .utf8)
        var (document, body) = try frontmatter.parse(text)
        let tags = try canonicalTags(db, document.tags)
        
        if tags != document.tags {
            document.tags = tags
            text = frontmatter.dump(document) + body
            
            try text.write(to: file, atomically: true, encoding: .utf8)
        }
        
        return try index(
            db,
            brain,
            file: file,
            document: document,
            body: body,
            text: text,
            now: Int(Date().timeIntervalSince1970)
        )
    }
    
    /// Projects a file that was already read. The id comes from where the file is, never from its frontmatter.
    @discardableResult
    func index(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        file: URL,
        document: FrontmatterDocument,
        body: String,
        text: String,
        now: Int
    ) throws -> String {
        let noteId = try brain.requireNoteId(of: file)
        let priority = document.priority.isEmpty ? "lazy" : document.priority
        
        guard ["eager", "lazy"].contains(priority) else {
            throw NotesError.invalidPriority(priority)
        }
        
        for action in document.governs where ActionName(action) == nil {
            throw NotesError.invalidAction(action)
        }
        
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        let editedAt = Int((attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
        
        try UpsertNoteRowOperation(
            note: NoteRow(
                id: noteId,
                title: document.title,
                summary: document.summary,
                priority: priority,
                stale: document.stale,
                template: document.template.flatMap { value in value.isEmpty ? nil : value },
                locked: document.locked,
                seed: document.seed,
                editedAt: editedAt,
                wordCount: sectionEdit.wordCount(body),
                sectionCount: sectionEdit.sectionCount(body),
                contentHash: noteFile.contentHash(text)
            )
        )
            .execute(db)
        try sourceBaseline.follow(db, noteId: noteId, paths: document.source)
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
