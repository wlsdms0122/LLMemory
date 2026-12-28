//
//  InvalidateHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct InvalidateHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "mark a note stale (frontmatter + DB) and ripple-flag inbound links. Refused for an eager note",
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
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = operation["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, db: db) {
            return rejection
        }
        
        let reading = try noteFile.readNoteIfPresent(at: context.brain.layout.file(forId: noteId))
        
        if reading?.document.priority == "eager" { return "cannot invalidate eager note: \(noteId)" }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = try operation.text("id")
        
        guard let path = try context.brain.notePath(db, noteId),
            FileManager.default.fileExists(atPath: path.path)
        else {
            throw OperationError.noteFileMissing(operation: "invalidate", id: noteId)
        }
        
        var (document, body) = try noteFile.parse(at: path)
        document.stale = true
        document.invalidatedAt = now
        
        if let reason = operation["reason"] as? String, !reason.isEmpty {
            document.invalidatedReason = frontmatter.reasonLine(reason)
        }
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: path)
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        try SetNoteStaleOperation(nid: noteId, stale: true).execute(db)
        try RecordNoteEventOperation(nid: noteId,
        kind: "invalidated",
        reason: operation["reason"] as? String,
        now: now
        ).execute(db)
        
        let reasonShort = (operation["reason"] as? String ?? "").unicodeScalarPrefix(100)
        
        _ = try FlagInboundReferrersOperation(
            targetId: noteId,
            reason: "invalidated: \(reasonShort)",
            now: now
        ).execute(db)
        
        return ["status": "ok", "path": path.path, "ids": [noteId], "note": "invalidated"]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        guard let noteId = operation["id"] as? String,
            let path = try context.brain.notePath(db, noteId)
        else {
            return []
        }
        
        return [path]
    }
    
    // MARK: - Private
}
