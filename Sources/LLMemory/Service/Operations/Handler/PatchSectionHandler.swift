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
            .required("section", ###"section path with heading marker, e.g. "## Title" or "## A > ### B" (level must strictly increase across ' > '). Use "(preamble)" to target the body before the first heading (the whole body when heading-free — e.g. an index/pointer note)."###),
            .required("action", role: .text, "one of: replace | append | prepend | remove"),
            .optional("content", role: .text, "body text; required for all actions except 'remove'. For 'replace': body only — must NOT start with a heading at level ≤ leaf"),
            .optional("subtree", ###"bool, default false. 'replace': false replaces the section's own text and keeps the sections below it, true replaces all of it. 'append': false adds at the end of its own text, before the first section below it, true adds after the last one. 'remove': false refuses a section that has others below it, true deletes them with it."###)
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
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let action = op["action"] as? String ?? ""
        
        if !OperationVocabulary.validPatchActions.contains(action) {
            return "invalid action: \(action) (expected \(OperationVocabulary.validPatchActions.sorted()))"
        }
        
        if action != "remove" && (op["content"] as? String ?? "").isEmpty {
            return "content required for action=\(action)"
        }
        
        let noteId = op["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, db: db) {
            return rejection
        }
        
        if (op["section"] as? String) == SectionEdit.preambleToken { return try rejectionOfPatch(op, context, db) }
        
        let sectionPath: SectionEdit.SectionPath
        do {
            sectionPath = try sectionEdit.parsePath(op["section"] as? String ?? "")
        } catch {
            return "invalid section path: \(error)"
        }
        
        if action == "replace" {
            let leafLevel = sectionPath.parts.last?.level ?? 1
            let content = op["content"] as? String ?? ""
            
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
        
        return try rejectionOfPatch(op, context, db)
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
            throw OperationError.noteFileMissing(op: "patch_section", id: noteId)
        }
        
        let (doc, body) = try noteFile.parse(at: path)
        let action = op["action"] as! String
        let subtree = op["subtree"] as? Bool ?? false
        let newBody = try patched(body, by: op)
        
        try (frontmatter.dump(doc) + newBody).write(to: path, atomically: true, encoding: .utf8)
        try noteIndexer.reindex(db, context.brain, file: path)
        
        let now = context.now
        
        try StampNoteLifecycleOperation(noteId: noteId, now: now, isNew: false).execute(db)
        try bookkeeper.recordEdit(
            db,
            nid: noteId,
            opLabel: "patch_section/\(action)",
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
    private func patched(_ body: String, by op: [String: Any]) throws -> String {
        try sectionEdit.applyPatch(
            body,
            section: op["section"] as? String ?? "",
            action: op["action"] as? String ?? "",
            content: op["content"] as? String ?? "",
            subtree: op["subtree"] as? Bool ?? false
        )
    }
    
    private func rejectionOfPatch(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let file = context.brain.layout.file(forId: op["id"] as? String ?? "")
        
        guard let body = try noteFile.readNoteIfPresent(at: file)?.body else { return nil }
        
        do {
            _ = try patched(body, by: op)
            
            return nil
        } catch {
            return "\(error)"
        }
    }
}
