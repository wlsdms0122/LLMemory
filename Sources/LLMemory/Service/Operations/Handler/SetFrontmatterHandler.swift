//
//  SetFrontmatterHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct SetFrontmatterHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "merge frontmatter fields (any field the note owns)",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("fields", "non-empty dict. Known: title|summary (\(SummaryLongRule.limit) characters or fewer)|tags|priority (eager has cap)|source|promoted_from|entities|governs. governs lists the actions the note is about (op names, or names your callers use): the note is given when one of them is taken. Any other key is a custom field (a one-line string, projected to note_extra); null removes it. Rejected: id/template/locked/stale/invalidated_*/trashed_* (each has its own op)")
        ],
        example: ##"{"op":"set_frontmatter","id":"my-note","fields":{"summary":"updated summary","affect":"high"}}"##
    )
    
    private let composer = NoteComposer()
    private let noteExistence = NoteExistence()
    private let bookkeeper = NoteWriteBookkeeper()
    
    private let frontmatter = Frontmatter()
    private let noteIndexer = NoteIndexer()
    
    private let noteFile = NoteFile()
    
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
        
        guard let fields = operation["fields"] as? [String: Any], !fields.isEmpty else {
            return "fields must be non-empty dict"
        }
        
        if let tags = fields["tags"] {
            guard let array = tags as? [Any], !array.isEmpty else {
                return "tags must be non-empty list"
            }
        }
        
        if let priority = fields["priority"] as? String,
            !OperationVocabulary.validPriority.contains(priority) {
            return "invalid priority: \(priority)"
        }
        
        do {
            var probe = FrontmatterDocument()
            
            if let path = try context.brain.notePath(db, noteId),
                let read = try noteFile.readNoteIfPresent(at: path) {
                probe = read.document
            }
            
            try composer.mergeFields(&probe, fields)
            _ = try frontmatter.dump(probe)
        } catch {
            return "\(error)"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let noteId = try operation.text("id")
        
        guard let path = try context.brain.notePath(db, noteId),
            FileManager.default.fileExists(atPath: path.path)
        else {
            throw OperationError.noteFileMissing(operation: "set_frontmatter", id: noteId)
        }
        
        var (document, body) = try noteFile.parse(at: path)
        let fields = operation["fields"] as? [String: Any] ?? [:]
        
        try composer.mergeFields(&document, fields)
        
        if fields["tags"] != nil { document.tags = try composer.canonicalTags(db, document.tags) }
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: path)
        
        let now = context.now
        
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        
        let keys = fields.keys.sorted().joined(separator: ",")
        
        try bookkeeper.recordEdit(db, nid: noteId, operationLabel: "set_frontmatter/\(keys)", now: now)
        
        return [
            "status": "ok",
            "path": path.path,
            "ids": [noteId],
            "note": "updated fields: \(fields.keys.sorted())"
        ]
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
