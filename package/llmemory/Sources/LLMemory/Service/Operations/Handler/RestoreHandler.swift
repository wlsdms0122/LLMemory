//
//  RestoreHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RestoreHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "restore a trashed note (cortex/.trash/) back to its address with a fresh DB row",
        fields: [
            .required("id", role: .noteId, "target note id; must exist in cortex/.trash/"),
            .optional("reason", role: .text, "lifecycle event reason recorded on restore")
        ],
        example: ##"{"op":"restore","id":"deleted-note","reason":"deleted by mistake"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    private let frontmatter = Frontmatter()
    private let noteIndexer = NoteIndexer()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = operation["id"] as? String ?? ""
        if try noteExistence.isTaken(noteId, context: context, db: db) {
            return "id collision: '\(noteId)' is already a live note, and restoring would overwrite it"
        }
        
        do {
            if try TrashedNoteLookup(layout: context.brain.layout).findTrashedFile(noteId) != nil { return nil }
        } catch {
            return "\(error)"
        }
        
        return "not in trash: \(noteId)"
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let noteId = try operation.text("id")
        let now = context.now
        
        guard let found = try TrashedNoteLookup(layout: context.brain.layout).findTrashedFile(noteId) else {
            throw OperationError.notInTrash(noteId)
        }
        
        let trashFile = found.url
        var document = found.document
        let body = found.body
        
        // A note that was deleted has ended, and what is away under its id is another. One whose file was put in the trash
        // by hand is itself what is away.
        if document.trashedAt != nil { try DeleteNoteIdentityOperation(nid: noteId).execute(db) }
        
        document.trashedAt = nil
        document.trashedReason = nil
        
        let destination = context.brain.layout.file(forId: noteId)
        
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: destination)
        try FileManager.default.removeItem(at: trashFile)
        try noteIndexer.reindex(db, context.brain, file: destination, change: .operation, at: now)
        try TouchNoteUsageOperation(noteId: noteId, now: now).execute(db)
        try RecordNoteEventOperation(nid: noteId,
        kind: "restored",
        reason: operation["reason"] as? String,
        now: now
        ).execute(db)
        
        return [
            "status": "ok",
            "path": destination.path,
            "ids": [noteId],
            "note": "restored from trash (fresh DB row)"
        ]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        let noteId = operation["id"] as? String ?? ""
        
        guard let found = try TrashedNoteLookup(layout: context.brain.layout).findTrashedFile(noteId) else { return [] }
        
        return [found.url, context.brain.layout.file(forId: noteId)]
    }
    
    // MARK: - Private
}
