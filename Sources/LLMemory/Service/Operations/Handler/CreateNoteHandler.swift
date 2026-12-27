//
//  CreateNoteHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct CreateNoteHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "create a new note (file + DB row)",
        fields: [
            .required("id", role: .noteId, "the note's address: dot-joined lowercase labels ([a-z0-9-]); `a.b.c` puts the file at cortex/a/b/c.md. unique across active notes"),
            .required("title", role: .text, "human-readable note title"),
            .required("tags", "non-empty string list: how the note is classified"),
            .required("summary", role: .text, "one-line summary used by retrieval, of \(SummaryLongRule.limit) characters or fewer"),
            .required("content", unless: "template", role: .text, "markdown body (frontmatter is generated). optional when 'template' is set, in which case the template frame is scaffolded as empty sections"),
            .optional("priority", role: .text, "'eager' | 'lazy' (default 'lazy'); eager has cap"),
            .optional("source", "string or list of source refs. Local absolute paths are drift-tracked (source_stale); URLs/dates/relative refs are kept as provenance only."),
            .optional("entities", "string list of named entities"),
            .optional("governs", "string list of the actions this note is about (op names, or names your callers use); the note is given when one of them is taken"),
            .optional("template", role: .text, "id of a template note this note follows (structured document). body must conform to the template frame; empty content is scaffolded"),
            .optional("locked", "bool. true → human-only: subsequent operations mutation is refused, file is edited directly"),
            .optional("rationale", role: .text, "lifecycle event reason recorded on creation")
        ],
        example: ##"{"op":"create_note","id":"persona.my-note","title":"...","tags":["persona"],"summary":"...","content":"# body"}"##
    )
    
    private let composer = NoteComposer()
    private let noteExistence = NoteExistence()
    private let sourceInput = NoteSourceInput()
    
    private let frontmatter = Frontmatter()
    private let noteIndexer = NoteIndexer()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let hasTemplate = (operation["template"] as? String).map { value in !value.isEmpty } ?? false
        
        if let rawLocked = operation["locked"], !(rawLocked is Bool) { return "locked must be bool" }
        
        if hasTemplate {
            let templateId = try operation.text("template")
            
            if !(try NoteExistsOperation(nid: templateId).execute(db)) {
                return "unknown template note: \(templateId)"
            }
        }
        
        let noteId = operation["id"] as? String ?? ""
        
        guard NoteAddress.isID(noteId) else { return "invalid id format: \(noteId)" }
        
        guard let tags = operation["tags"] as? [Any], !tags.isEmpty else {
            return "tags must be non-empty list"
        }
        
        let priority = operation["priority"] as? String ?? "lazy"
        
        if !OperationVocabulary.validPriority.contains(priority) { return "invalid priority: \(priority)" }
        
        if let rejection = sourceInput.sourceInputError(operation["source"]) { return rejection }
        
        do {
            var probe = FrontmatterDocument()
            
            try composer.mergeFields(&probe, operation.fields.filter { entry in ["title", "summary", "tags", "entities"].contains(entry.key) })
            try composer.mergeFields(&probe, noteFields(of: operation))
            _ = try frontmatter.dump(probe)
        } catch {
            return "\(error)"
        }
        
        if try noteExistence.isTaken(noteId, context: context, db: db) {
            return "id collision: \(noteId) (use patch_section to update)"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = try operation.text("id")
        let path = context.brain.layout.file(forId: noteId)
        
        try FileManager.default.createDirectory(
            at: path.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        
        let body = try composer.composeCreateBody(operation, db, context.brain)
        var document = FrontmatterDocument(
            title: operation["title"] as? String ?? "",
            priority: operation["priority"] as? String ?? "lazy",
            summary: operation["summary"] as? String ?? "",
            tags: (operation["tags"] as? [Any])?.compactMap { tag in tag as? String } ?? []
        )
        document.template = (operation["template"] as? String).flatMap { value in
            value.isEmpty ? nil : value
        }
        
        if (operation["locked"] as? Bool) == true { document.locked = true }
        
        if operation["source"] != nil {
            document.source = try sourceInput.finalizeSource(operation["source"])
        }
        
        document.entities = (operation["entities"] as? [Any])?.compactMap { entity in entity as? String }
        
        document.tags = try composer.canonicalTags(db, document.tags)
        
        try composer.mergeFields(&document, noteFields(of: operation))
        try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: path)
        
        // A note that is made is another than the one that is away under its id.
        try DeleteNoteIdentityOperation(nid: noteId).execute(db)
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        try RecordNoteEventOperation(nid: noteId,
        kind: "created",
        reason: operation["rationale"] as? String,
        now: now
        ).execute(db)
        
        return [
            "status": "ok",
            "path": path.path,
            "ids": [noteId],
            "note": "created at \(context.brain.layout.relativeFile(forId: noteId))"
        ]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        (operation["id"] as? String).map { id in [context.brain.layout.file(forId: id)] } ?? []
    }
    
    // MARK: - Private
    /// What the note keeps of the operation in its front matter as given.
    private func noteFields(of operation: OperationPayload) -> [String: Any] {
        operation.fields.filter { entry in entry.key == "governs" }
            .merging(schema.undeclaredFields(in: operation)) { governs, _ in governs }
    }
}
