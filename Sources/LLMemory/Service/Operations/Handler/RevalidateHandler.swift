//
//  RevalidateHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RevalidateHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "clear stale flag on a previously-invalidated note",
        fields: [
            .required("id", role: .noteId, "target note id; must currently be stale=true"),
            .required("reason", role: .text, "why it's valid again; recorded in lifecycle")
        ],
        example: ##"{"op":"revalidate","id":"my-note","reason":"verified against current source"}"##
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
        
        if reading?.document.stale == false { return "note is not stale: \(noteId)" }
        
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
            throw OperationError.noteFileMissing(operation: "revalidate", id: noteId)
        }
        
        var (document, body) = try noteFile.parse(at: path)
        document.stale = false
        document.invalidatedAt = nil
        document.invalidatedReason = nil
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: path)
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        try SetNoteStaleOperation(nid: noteId, stale: false).execute(db)
        try RecordNoteEventOperation(nid: noteId,
        kind: "revalidated",
        reason: operation["reason"] as? String,
        now: now
        ).execute(db)
        
        return ["status": "ok", "path": path.path, "ids": [noteId], "note": "revalidated"]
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
