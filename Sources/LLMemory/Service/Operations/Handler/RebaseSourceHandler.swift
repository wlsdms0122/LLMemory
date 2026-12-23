//
//  RebaseSourceHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RebaseSourceHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "assert the note was verified against its current source files (no file edit): re-baseline the source fingerprint and clear source_stale",
        fields: [
            .required("id", role: .noteId, "target note id; must have a drift-tracked source"),
            .required("reason", "how the sources were verified/reconciled (recorded in note_lifecycle_events)")
        ],
        example: ##"{"op":"rebase_source","id":"my-note","reason":"note updated to reflect the reworked source file"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = op["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, context: context, db: db) {
            return rejection
        }
        
        if !(try NoteSourceTrackedOperation(nid: noteId).execute(db)) {
            return "note has no drift-tracked source: \(noteId)"
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = op["id"] as! String
        
        try RebaseNoteSourceOperation(
            noteId: noteId,
            paths: try SourceVerifier().declaredPaths(db, context.brain, noteId: noteId),
            now: now
        ).execute(db)
        try RecordNoteLifecycleEventOperation(nid: noteId,
        kind: "source_rebased",
        reason: op["reason"] as? String,
        now: now
        ).execute(db)
        
        return ["status": "ok", "ids": [noteId], "note": "source re-baselined"]
    }
    
    // MARK: - Private
}
