//
//  ResolveFlagHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct ResolveFlagHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "take a maintenance flag off a note. Its history keeps that it was resolved. One that is not there is a no-op.",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("kind", role: .text, "flag kind to resolve (reconsolidate / stale_ref)"),
            .optional("reason", role: .text, "what changed to resolve it (recorded in note_events)")
        ],
        example: ##"{"op":"resolve_flag","id":"my-note","kind":"reconsolidate","reason":"merged with sibling"}"##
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
        let resolved = try ResolveRippleFlagOperation(
            noteId: noteId,
            kind: kind,
            reason: operation["reason"] as? String,
            now: now
        ).execute(db)
        
        return [
            "status": "ok",
            "ids": [noteId],
            "note": resolved > 0
                ? "resolved \(kind)"
                : "no flag of kind \(kind)"
        ]
    }
    
    // MARK: - Private
}
