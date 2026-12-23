//
//  InvalidateHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct InvalidateHandler: OperationHandling {
    // MARK: - Property
    let writesNotes = true
    let schema = OperationSchema(
        summary: "mark a note stale (frontmatter + DB) and ripple-flag inbound links",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("reason", role: .text, "why this note is stale; recorded in frontmatter + lifecycle")
        ],
        example: ##"{"op":"invalidate","id":"my-note","reason":"superseded by newer source"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    private let noteIndexer = NoteIndexer()
    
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
        
        let reading = try noteFile.readNoteIfPresent(at: context.brain.layout.file(forId: noteId))
        
        if reading?.document.priority == "eager" { return "cannot invalidate eager note: \(noteId)" }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = op["id"] as! String
        
        guard let path = try context.brain.notePath(db, noteId),
            FileManager.default.fileExists(atPath: path.path)
        else {
            throw OperationError.noteFileMissing(op: "invalidate", id: noteId)
        }
        
        var (doc, body) = try noteFile.parse(at: path)
        doc.stale = true
        doc.invalidatedAt = now
        
        if let reason = op["reason"] as? String, !reason.isEmpty {
            doc.invalidatedReason = frontmatter.reasonLine(reason)
        }
        
        try (frontmatter.dump(doc) + body).write(to: path, atomically: true, encoding: .utf8)
        try noteIndexer.reindex(db, context.brain, file: path)
        try SetNoteStaleOperation(nid: noteId, stale: true).execute(db)
        try RecordNoteLifecycleEventOperation(nid: noteId,
        kind: "invalidated",
        reason: op["reason"] as? String,
        now: now
        ).execute(db)
        
        let reasonShort = (op["reason"] as? String ?? "").unicodeScalarPrefix(100)
        
        _ = try FlagInboundReferrersOperation(
            targetId: noteId,
            reason: "invalidated: \(reasonShort)",
            now: now
        ).execute(db)
        
        return ["status": "ok", "path": path.path, "ids": [noteId], "note": "invalidated"]
    }
    
    func effect(_ op: [String: Any]) -> [String: [String]] {
        ["invalidates": [op["id"] as? String ?? ""]]
    }
    
    func touches(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        guard let noteId = op["id"] as? String,
            let path = try context.brain.notePath(db, noteId)
        else {
            return []
        }
        
        return [path]
    }
    
    // MARK: - Private
}
