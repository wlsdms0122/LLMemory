//
//  PatchSectionHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct PatchSectionHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "section-level surgical edit (replace/append/prepend/remove)",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("section", ###"section path with heading marker, e.g. "## Title" or "## A > ### B" (level must strictly increase across ' > '). Use "(preamble)" to target the body before the first heading (the whole body when heading-free, e.g. an index/pointer note)."###),
            .required("action", role: .text, "one of: replace | append | prepend | remove"),
            .optional("content", role: .text, "body text; required for all actions except 'remove'. For 'replace': body only, must NOT start with a heading at level ≤ leaf"),
            .optional("subtree", ###"bool, default false. 'replace': false replaces the section's own text and keeps the sections below it, true replaces all of it, and the answer lists each section below that `content` does not have. 'append': false adds at the end of its own text, before the first section below it, true adds after the last one. 'remove': false refuses a section that has others below it, true deletes them with it."###)
        ],
        example: ###"{"op":"patch_section","id":"my-note","section":"## Related","action":"append","content":"- a new item"}"###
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
        let action = operation["action"] as? String ?? ""
        
        if !OperationVocabulary.validPatchActions.contains(action) {
            return "invalid action: \(action) (expected \(OperationVocabulary.validPatchActions.sorted()))"
        }
        
        if action != "remove" && (operation["content"] as? String ?? "").isEmpty {
            return "content required for action=\(action)"
        }
        
        let noteId = operation["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, db: db) {
            return rejection
        }
        
        if (operation["section"] as? String) == SectionEdit.preambleToken { return try rejectionOfPatch(operation, context, db) }
        
        let sectionPath: SectionEdit.SectionPath
        do {
            sectionPath = try sectionEdit.parsePath(operation["section"] as? String ?? "")
        } catch {
            return "invalid section path: \(error)"
        }
        
        if action == "replace" {
            let leafLevel = sectionPath.parts.last?.level ?? 1
            let content = operation["content"] as? String ?? ""
            
            for line in content.textLines() {
                if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                
                let nsLine = line as NSString
                
                if let match = OperationVocabulary.headingMarkerRegex.firstMatch(
                    in: line,
                    range: NSRange(location: 0, length: nsLine.length)
                ) {
                    let hashes = nsLine.substring(with: match.range(at: 1))
                    let title = nsLine.substring(with: match.range(at: 2))
                    
                    if hashes.count <= leafLevel {
                        let truncated = String(title.prefix(40))
                        
                        return "replace preserves the existing heading; content must not start with a heading at level ≤ \(leafLevel). pass section body only (drop the leading '\(hashes) \(truncated)' line)"
                    }
                }
                
                break
            }
        }
        
        return try rejectionOfPatch(operation, context, db)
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
            throw OperationError.noteFileMissing(operation: "patch_section", id: noteId)
        }
        
        let (document, body) = try noteFile.parse(at: path)
        let action = try operation.text("action")
        let subtree = operation["subtree"] as? Bool ?? false
        let newBody = try patched(body, by: operation)
        
        try context.brain.layout.writer.write(frontmatter.dump(document) + newBody, to: path)
        
        let now = context.now
        
        try noteIndexer.reindex(db, context.brain, file: path, change: .operation, at: now)
        try bookkeeper.recordEdit(
            db,
            nid: noteId,
            operationLabel: "patch_section/\(action)",
            now: now
        )
        
        let isSubtreeAction = action == "replace" || action == "remove" || action == "append"
        let noteSuffix = (subtree && isSubtreeAction) ? " (subtree)" : ""
        
        return [
            "status": "ok",
            "path": path.path,
            "ids": [noteId],
            "note": "patch_section action=\(action)\(noteSuffix)"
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
    
    func removes(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [RemovedSection] {
        let noteId = try operation.text("id")
        
        guard let section = operation["section"] as? String, section != SectionEdit.preambleToken,
            let path = try context.brain.notePath(db, noteId)
        else {
            return []
        }
        
        let body = try noteFile.parse(at: path).1
        
        return try sectionEdit.sectionsLost(
            below: sectionEdit.parsePath(section),
            from: body,
            to: patched(body, by: operation)
        )
            .map { lost in RemovedSection(id: noteId, section: lost) }
    }
    
    // MARK: - Private
    private func patched(_ body: String, by operation: OperationPayload) throws -> String {
        try sectionEdit.applyPatch(
            body,
            section: operation["section"] as? String ?? "",
            action: operation["action"] as? String ?? "",
            content: operation["content"] as? String ?? "",
            subtree: operation["subtree"] as? Bool ?? false
        )
    }
    
    private func rejectionOfPatch(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let file = context.brain.layout.file(forId: operation["id"] as? String ?? "")
        
        guard let body = try noteFile.readNoteIfPresent(at: file)?.body else { return nil }
        
        do {
            _ = try patched(body, by: operation)
            
            return nil
        } catch {
            return "\(error)"
        }
    }
}
