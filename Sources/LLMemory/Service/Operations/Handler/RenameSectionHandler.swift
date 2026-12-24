//
//  RenameSectionHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RenameSectionHandler: OperationHandling {
    // MARK: - Property
    let writesNotes = true
    let schema = OperationSchema(
        summary: "rename a section heading in place (level preserved)",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("section", ###"section path with heading marker, e.g. "## Old title""###),
            .required("new_title", role: .text, "new heading text (no marker — level is preserved)")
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
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = op["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, context: context, db: db) {
            return rejection
        }
        
        do {
            _ = try sectionEdit.parsePath(op["section"] as? String ?? "")
        } catch {
            return "invalid section path: \(error)"
        }
        
        let form = FrontmatterValue()
        
        guard let title = op["new_title"] as? String, !form.trimmed(title).isEmpty, form.isOneLine(title) else {
            return "new_title must be one line with something on it"
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let noteId = op["id"] as! String
        
        guard let path = try context.brain.notePath(db, noteId),
            FileManager.default.fileExists(atPath: path.path)
        else {
            throw OperationError.noteFileMissing(op: "rename_section", id: noteId)
        }
        
        let (doc, body) = try noteFile.parse(at: path)
        let sectionPath = try sectionEdit.parsePath(op["section"] as! String)
        let newTitle = op["new_title"] as! String
        let newBody = try sectionEdit.rename(body, path: sectionPath, newTitle: newTitle)
        
        try (frontmatter.dump(doc) + newBody).write(to: path, atomically: true, encoding: .utf8)
        try noteIndexer.reindex(db, context.brain, file: path)
        
        let now = context.now
        
        try StampNoteLifecycleOperation(noteId: noteId, now: now, isNew: false).execute(db)
        try bookkeeper.recordEdit(db, nid: noteId, opLabel: "rename_section", now: now)
        
        return [
            "status": "ok",
            "path": path.path,
            "ids": [noteId],
            "note": "renamed: \(newTitle)"
        ]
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
