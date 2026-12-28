//
//  FlagHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct FlagHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "attach a maintenance flag to a note (no file edit). re-flagging same kind increments flag_count + bumps last_flagged_at + clears resolved_at.",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("kind", role: .text, "one of: reconsolidate | stale_ref"),
            .required("reason", role: .text, "human-readable rationale for the flag")
        ],
        example: ##"{"op":"flag","id":"my-note","kind":"reconsolidate","reason":"two near-duplicate notes detected"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let kind = operation["kind"] as? String ?? ""
        
        if !OperationVocabulary.flagKinds.contains(kind) { return "invalid flag kind: \(kind)" }
        
        return try noteExistence.rejectionForUnknown(operation["id"] as? String ?? "", db: db)
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = try operation.text("id")
        let kind = try operation.text("kind")
        
        try AddRippleFlagOperation(
            noteId: noteId,
            kind: kind,
            reason: operation["reason"] as? String ?? "",
            now: now
        ).execute(db)
        
        return ["status": "ok", "ids": [noteId], "note": "flagged \(kind)"]
    }
    
    // MARK: - Private
}
