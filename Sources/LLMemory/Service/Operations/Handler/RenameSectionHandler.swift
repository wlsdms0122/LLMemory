//
//  RenameSectionHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RenameSectionHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "rename a section heading in place (level preserved)",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("section", ###"section path with heading marker, e.g. "## Old title""###),
            .required("new_title", role: .text, "new heading text (no marker, level is preserved)")
        ],
        example: ###"{"op":"rename_section","id":"my-note","section":"## Old title","new_title":"New title"}"###
    )
    
    private let noteExistence = NoteExistence()
    private let bookkeeper = NoteWriteBookkeeper()
    
    private let sectionEdit = SectionEdit()
    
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
        
        do {
            _ = try sectionEdit.parsePath(operation["section"] as? String ?? "")
        } catch {
            return "invalid section path: \(error)"
        }
        
        let form = FrontmatterValue()
        
        guard let title = operation["new_title"] as? String, !form.trimmed(title).isEmpty, form.isOneLine(title) else {
            return "new_title must be one line with something on it"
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
            throw OperationError.noteFileMissing(operation: "rename_section", id: noteId)
        }
        
        let (document, body) = try noteFile.parse(at: path)
        let sectionPath = try sectionEdit.parsePath(operation.text("section"))
        let newTitle = try operation.text("new_title")
        let newBody = try sectionEdit.rename(body, path: sectionPath, newTitle: newTitle)
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + newBody, to: path)
        
        let now = context.now
        
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        try bookkeeper.recordEdit(db, nid: noteId, operationLabel: "rename_section", now: now)
        
        return [
            "status": "ok",
            "path": path.path,
            "ids": [noteId],
            "note": "renamed: \(newTitle)"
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
