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
    private let changeRecorder = NoteChangeRecorder()
    
    // MARK: - Initializer
    // MARK: - Public
    /// Projects a file that an operation wrote. Returns the id the file is addressed by.
    @discardableResult
    func reindex(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        file: URL,
        change: NoteChange,
        at now: Int
    ) throws -> String {
        let contents = try noteFile.contents(of: file)
        
        return try index(
            db,
            brain,
            file: file,
            reading: frontmatter.read(contents),
            contentHash: noteFile.contentHash(contents),
            change: change,
            now: now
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
        change: NoteChange,
        now: Int
    ) throws -> String {
        let noteId = try brain.requireNoteId(of: file)
        let document = reading.document
        let body = reading.body
        
        try changeRecorder.record(db, noteId: noteId, file: file, reading: reading, change: change, at: now)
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
        
        try ReplaceNoteTagsOperation(noteId: noteId, tags: document.tags).execute(db)
        try ReplaceNoteExtraOperation(noteId: noteId, extra: document.extra).execute(db)
        try ReplaceNoteActionsOperation(noteId: noteId, actions: document.governs).execute(db)
        try ReplaceNoteEntitiesOperation(noteId: noteId, entities: document.entities ?? []).execute(db)
        try indexText(db, noteId: noteId, title: document.title, summary: document.summary, body: body)
        try RefreshReferenceLinksOperation(
            nid: noteId,
            markers: noteFile.citations(in: body).subtracting([noteId]),
            now: now
        )
            .execute(db)
        
        return noteId
    }
    
    /// Writes the search entries of a note in place of those it has.
    func indexText(
        _ db: StoreTransaction,
        noteId: String,
        title: String,
        summary: String,
        body: String
    ) throws {
        try IndexNoteFTSOperation(
            noteId: noteId,
            title: title,
            summary: summary,
            body: body,
            sections: sectionEdit.sectionRows(body).rows.map { row in (path: row.path, text: row.text) }
        )
            .execute(db)
    }
    
    // MARK: - Private
}
