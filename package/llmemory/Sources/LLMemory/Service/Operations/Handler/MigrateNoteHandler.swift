//
//  MigrateNoteHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct MigrateNoteHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "re-address a note: the file relocates to match the new id and every citation of the old id is rewritten",
        fields: [
            .required("id", role: .noteId, "current note id"),
            .required("new_id", role: .noteId, "new id: dot-joined labels; the file moves to match")
        ],
        example: ##"{"op":"migrate_note","id":"flow.my-note","new_id":"flow.review.my-note"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    private let frontmatter = Frontmatter()
    private let noteFile = NoteFile()
    private let noteIndexer = NoteIndexer()
    
    private let citationRewriter = CitationRewriter()
    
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
        
        let newId = (operation["new_id"] as? String) ?? noteId
        
        guard NoteAddress.isID(newId) else { return "invalid new_id format: \(newId)" }
        
        if newId != noteId, try noteExistence.isTaken(newId, context: context, db: db) {
            return "new_id collision: \(newId)"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let targetId = try operation.text("id")
        let newId = (operation["new_id"] as? String) ?? targetId
        let newPath = context.brain.layout.file(forId: newId)
        
        guard let sourcePath = try context.brain.notePath(db, targetId),
            FileManager.default.fileExists(atPath: sourcePath.path)
        else {
            throw OperationError.noteFileMissing(operation: "migrate_note", id: targetId)
        }
        
        let (document, body) = try noteFile.parse(at: sourcePath)
        
        try FileManager.default.createDirectory(
            at: newPath.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        
        let now = context.now
        // What the note writes of its own id would otherwise cite whatever takes that id later.
        let ownText = noteFile.rewritingCitations(in: body, from: targetId, to: newId)
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + ownText, to: newPath)
        
        if newPath != sourcePath {
            try FileManager.default.removeItem(at: sourcePath)
        }
        
        if newId != targetId {
            try DeleteNoteIdentityOperation(nid: newId).execute(db)
            try RenameNoteIdentityOperation(from: targetId, to: newId).execute(db)
        }
        
        try noteIndexer.reindex(db, context.brain, file: newPath, change: .renaming, at: now)
        
        var rewritten: [String] = []
        
        if newId != targetId {
            try RecordNoteEventOperation(nid: newId, kind: "renamed", reason: "from \(targetId)", now: now).execute(db)
            try NormalizeUndirectedLinksOperation(nodeId: newId).execute(db)
            
            // After the new id exists, so the rewritten citations resolve
            // to it on reindex rather than dangling for an instant.
            rewritten = try citationRewriter.rewrite(db, context.brain, from: targetId, to: newId, at: now)
        }
        
        let citations = rewritten.isEmpty
            ? ""
            : " (\(rewritten.count) citing note\(rewritten.count == 1 ? "" : "s") rewritten)"
        
        return [
            "status": "ok",
            "path": newPath.path,
            "ids": [newId] + rewritten,
            "note": "migrated \(targetId) -> \(newId)\(citations)"
        ]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        var paths: [URL] = []
        
        if let noteId = operation["id"] as? String, let source = try context.brain.notePath(db, noteId) {
            paths.append(source)
        }
        
        guard let targetId = operation["id"] as? String else { return paths }
        
        paths.append(context.brain.layout.file(forId: (operation["new_id"] as? String) ?? targetId))
        
        // The write rewrites the notes that cite this id, so they belong in the snapshot for a rollback to restore.
        for source in try FetchCitingNoteIdsOperation(marker: targetId).execute(db) {
            paths.append(context.brain.layout.file(forId: source))
        }
        
        return paths
    }
    
    // MARK: - Private
}
