//
//  DeleteNoteHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct DeleteNoteHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "soft-delete a note: file moves to cortex/.trash/, DB row removed; refuses if deliberate inbound links exist (reference/lineage, while learned cooccur/assoc do not block). A note whose file is away can be named too, which ends what is kept of it",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("reason", role: .text, "why deleting; recorded in trashed frontmatter (≤200 chars)"),
            .optional("force", "boolean; if true, bypasses the deliberate-inbound-link check")
        ],
        example: ##"{"op":"delete_note","id":"obsolete","reason":"merged into newer-note"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = operation["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForEnding(noteId, context: context, db: db) {
            return rejection
        }
        
        if (operation["force"] as? Bool) == true { return nil }
        
        let inbound = try FetchInboundBlockersOperation(noteId: noteId).execute(db)
        
        if !inbound.isEmpty {
            return "inbound links exist (src: \(inbound.joined(separator: ", "))). Resolve them or set force=true"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let noteId = try operation.text("id")
        let now = context.now
        
        let source = context.brain.layout.file(forId: noteId)
        
        try RemoveNoteRowsOperation(
            nid: noteId,
            flagReason: "deleted \(noteId)",
            now: now
        ).execute(db)
        
        // Safe to move here: `touches` names both this file and its trash
        // destination, so a rollback of the surrounding batch restores them.
        let trashPath = try Trash(layout: context.brain.layout).file(source, reason: operation["reason"] as? String ?? "", now: now)
        
        let reasonShort = (operation["reason"] as? String ?? "").unicodeScalarPrefix(80)
        
        return [
            "status": "ok",
            "ids": [noteId],
            "path": (trashPath ?? source).path,
            "note": "deleted (backup at .trash/, reason: \(reasonShort))"
        ]
    }
    
    func ends(_ operation: OperationPayload) -> [String] {
        [operation["id"] as? String ?? ""]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        guard let noteId = operation["id"] as? String,
            let source = try context.brain.notePath(db, noteId)
        else {
            return []
        }
        
        return Trash(layout: context.brain.layout).destination(of: source).map { destination in [source, destination] } ?? [source]
    }
    
    // MARK: - Private
}
