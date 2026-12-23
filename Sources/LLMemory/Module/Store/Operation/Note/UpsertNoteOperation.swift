//
//  UpsertNoteOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLite

// notes-row operations — the core catalog row, its FTS projection,
// reference links, and lifecycle provenance. File-level note reading stays
// in NoteFile.
struct UpsertNoteOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, URL, FrontmatterDocument, String, String?, Int)
    // The address the file was resolved to. It arrives resolved: a file's
    // location is its id, and that grammar is not the store's.
    let noteId: String
    let file: URL
    let fields: FrontmatterDocument
    let body: String
    let raw: String?
    let now: Int

    private let sectionEdit = SectionEdit()

    private let noteFile = NoteFile()

    // MARK: - Initializer
    init(
        noteId: String,
        file: URL,
        fields: FrontmatterDocument,
        body: String,
        raw: String? = nil,
        now: Int
    ) {
        self.noteId = noteId
        self.file = file
        self.fields = fields
        self.body = body
        self.raw = raw
        self.now = now
    }

    // MARK: - Public
    @discardableResult
    func execute(_ db: Database) throws -> String {
        // Whatever the caller carried in `fields` is not consulted for the id
        // — there is one source, so there is nothing to reconcile and no way
        // for a row to point somewhere its file is not.
        let priority = fields.priority.isEmpty ? "lazy" : fields.priority

        guard ["eager", "lazy"].contains(priority) else {
            throw NoteProjectionError.invalidPriority(priority)
        }

        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        let mtime = Int((attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)

        let staleFlag = fields.stale ? 1 : 0
        let templateValue = fields.template.flatMap { value in value.isEmpty ? nil : value }
        let lockedFlag = fields.locked ? 1 : 0
        let seedFlag = fields.seed ? 1 : 0
        let wordCount = sectionEdit.wordCount(body)
        let sectionCount = sectionEdit.sectionCount(body)
        let contentHash = noteFile.contentHash(
            try raw ?? String(contentsOf: file, encoding: .utf8)
        )

        try db.execute(sql: """
            INSERT INTO notes (id, title, summary, priority,
                               stale, template, locked, seed,
                               edited_at, word_count, section_count, content_hash)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              title=excluded.title, summary=excluded.summary,
              priority=excluded.priority,
              stale=excluded.stale,
              template=excluded.template, locked=excluded.locked,
              seed=excluded.seed,
              edited_at=excluded.edited_at,
              word_count=excluded.word_count,
              section_count=excluded.section_count,
              content_hash=excluded.content_hash
            """, arguments: [
                noteId,
                fields.title, fields.summary,
                priority, staleFlag,
                templateValue, lockedFlag, seedFlag,
                mtime, wordCount, sectionCount, contentHash
            ])
        try db.execute(
            sql: "INSERT OR IGNORE INTO note_usage (note_id, created_at) VALUES (?, ?)",
            arguments: [noteId, mtime]
        )
        try ProjectNoteRefsOperation(noteId: noteId, paths: fields.source, now: now).execute(db)
        try db.execute(sql: "DELETE FROM tags WHERE note_id = ?", arguments: [noteId])

        for tag in fields.tags {
            let canonical = try CanonicalizeTagOperation(tag: tag).execute(db)

            try EnsureTagOperation(tag: canonical, now: now).execute(db)
            try db.execute(
                sql: "INSERT OR IGNORE INTO tags (note_id, tag) VALUES (?, ?)",
                arguments: [noteId, canonical]
            )
        }

        try db.execute(sql: "DELETE FROM note_extra WHERE note_id = ?", arguments: [noteId])

        for key in fields.extra.keys.sorted() {
            try db.execute(
                sql: "INSERT INTO note_extra (note_id, key, value) VALUES (?, ?, ?)",
                arguments: [noteId, key, fields.extra[key]]
            )
        }

        try ReconcileNoteEntitiesOperation(
            entities: fields.entities ?? [],
            noteId: noteId,
            now: now
        )
            .execute(db)
        try ReindexNoteFTSOperation(
            noteId: noteId,
            title: fields.title,
            summary: fields.summary,
            body: body
        )
            .execute(db)
        try RefreshReferenceLinksOperation(nid: noteId, body: body, now: now).execute(db)

        return noteId
    }

    // MARK: - Private
}
