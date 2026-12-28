//
//  LinkLineageHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct LinkLineageHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "record a lineage fact between two notes (promoted_to / supersedes / merge_ancestor) "
        + "at full weight, decay-exempt. Use when a note was extracted from, replaces, or "
        + "descends from another, not for semantic association (that is propose_link).",
        fields: [
            .required("src", role: .noteId, "subject of the relation: read the edge as the sentence "
                + "`src <kind> dst`, so which note goes here depends on the kind (see below)"),
            .required("dst", role: .noteId, "object of the relation"),
            .required("kind", role: .text, "'promoted_to' (src=origin journal, dst=the note extracted from it) "
                + "| 'supersedes' (src=the replacement, dst=what it replaces) "
                + "| 'merge_ancestor' (src=surviving note, dst=the note merged away)"),
            .optional("reason", role: .text, "why this lineage holds; recorded on src's lifecycle")
        ],
        example: ##"{"op":"link_lineage","src":"bk-5262-rc1-260524","dst":"deploy-approval-policy","kind":"promoted_to","reason":"the recurring pattern, written as a principle"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let rawKind = operation["kind"] as? String ?? ""
        let lineage = LinkKind.rawValues { kind in kind.isLineage }
        
        guard lineage.contains(rawKind) else {
            return "invalid lineage kind: \(rawKind) (expected \(lineage.sorted().joined(separator: " | ")))"
        }
        
        let source = operation["src"] as? String ?? ""
        let destination = operation["dst"] as? String ?? ""
        
        if source == destination { return "src and dst must differ: \(source)" }
        
        if let rejection = try noteExistence.rejectionForUnknown(source, db: db) {
            return rejection
        }
        
        return try noteExistence.rejectionForUnknown(destination, db: db)
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let source = try operation.text("src")
        let destination = try operation.text("dst")
        let name = try operation.text("kind")
        
        guard let kind = LinkKind(rawValue: name) else { throw OperationError.unknownLinkKind(name) }
        
        try InsertLineageLinkOperation(source: source, destination: destination, kind: kind, now: now).execute(db)
        
        let reason = operation["reason"] as? String
        
        try RecordNoteEventOperation(
            nid: source,
            kind: kind.rawValue,
            reason: reason,
            now: now
        ).execute(db)
        
        return [
            "status": "ok",
            "ids": [source, destination],
            "note": "recorded \(kind.rawValue): \(source) → \(destination)"
        ]
    }
    
    // MARK: - Private
}
