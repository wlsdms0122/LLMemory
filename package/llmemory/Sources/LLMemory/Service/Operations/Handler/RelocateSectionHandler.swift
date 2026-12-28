//
//  RelocateSectionHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RelocateSectionHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "move a section from one note to another (extract from src + insert into dst)",
        fields: [
            .required("from_id", role: .noteId, "source note id"),
            .required("to_id", role: .noteId, "destination note id (must differ from from_id)"),
            .required("section", ###"section path with heading marker, e.g. "## Title""###),
            .optional("position", ###"insertion target in dst: "end" (default) | "start" | {"after": "## path"} | {"before": "## path"}"###)
        ],
        example: ###"{"op":"relocate_section","from_id":"src-note","to_id":"dst-note","section":"## Appendix","position":"end"}"###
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
        let fromId = operation["from_id"] as? String ?? ""
        let toId = operation["to_id"] as? String ?? ""
        
        if fromId == toId { return "from_id and to_id must differ" }
        
        if let rejection = try noteExistence.rejectionForUnknown(fromId, db: db) {
            return rejection
        }
        
        if let rejection = try noteExistence.rejectionForUnknown(toId, db: db) {
            return rejection
        }
        
        do {
            _ = try sectionEdit.parsePath(operation["section"] as? String ?? "")
        } catch {
            return "invalid section path: \(error)"
        }
        
        let position = operation["position"] ?? "end"
        
        if let anchor = position as? String, anchor == "end" || anchor == "start" {
            return nil
        }
        
        if let anchor = position as? [String: Any] {
            guard let raw = anchor["after"] ?? anchor["before"] else {
                return "position dict requires after or before"
            }
            
            guard let path = raw as? String, !path.isEmpty else {
                return "position anchor must be a section path string"
            }
            
            do {
                _ = try sectionEdit.parsePath(path)
            } catch {
                return "invalid position anchor path: \(error)"
            }
            
            return nil
        }
        
        return "position must be 'end'/'start' or {after|before: <path>}"
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let fromId = try operation.text("from_id")
        let toId = try operation.text("to_id")
        
        guard let sourcePath = try context.brain.notePath(db, fromId),
            FileManager.default.fileExists(atPath: sourcePath.path),
            let destinationPath = try context.brain.notePath(db, toId),
            FileManager.default.fileExists(atPath: destinationPath.path)
        else {
            throw OperationError.noteFileMissing(operation: "relocate_section", id: "\(fromId) or \(toId)")
        }
        
        let (sourceDocument, sourceBody) = try noteFile.parse(at: sourcePath)
        let (destinationDocument, destinationBody) = try noteFile.parse(at: destinationPath)
        let sectionPath = try sectionEdit.parsePath(operation.text("section"))
        let (extracted, sourceRemainder) = try sectionEdit.extract(sourceBody, paths: [sectionPath])
        let position = operation["position"] ?? "end"
        let newDestination: String
        
        if let anchor = position as? String, anchor == "end" {
            newDestination = try sectionEdit.insert(
                destinationBody,
                newSectionText: extracted,
                anchor: .atEnd
            )
        } else if let anchor = position as? String, anchor == "start" {
            newDestination = extracted + (extracted.hasSuffix("\n") ? "" : "\n") + destinationBody
        } else if let anchor = position as? [String: Any],
            let after = anchor["after"] as? String {
            newDestination = try sectionEdit.insert(
                destinationBody,
                newSectionText: extracted,
                anchor: .after(try sectionEdit.parsePath(after))
            )
        } else if let anchor = position as? [String: Any],
            let before = anchor["before"] as? String {
            newDestination = try sectionEdit.insert(
                destinationBody,
                newSectionText: extracted,
                anchor: .before(try sectionEdit.parsePath(before))
            )
        } else {
            throw OperationError.unreadablePosition(String(describing: position))
        }
        
        try context.brain.layout.writer.write(frontmatter.dump(sourceDocument) + sourceRemainder, to: sourcePath)
        try context.brain.layout.writer.write(frontmatter.dump(destinationDocument) + newDestination, to: destinationPath)
        
        let now = context.now
        
        try noteIndexer.reindex(db, context.brain, file: sourcePath, change: .operation, at: now)
        try noteIndexer.reindex(db, context.brain, file: destinationPath, change: .operation, at: now)
        try bookkeeper.recordEdit(
            db,
            nid: fromId,
            operationLabel: "relocate_section/from→\(toId)",
            now: now
        )
        try bookkeeper.recordEdit(
            db,
            nid: toId,
            operationLabel: "relocate_section/from←\(fromId)",
            now: now
        )
        
        return [
            "status": "ok",
            "paths": [sourcePath.path, destinationPath.path],
            "ids": [fromId, toId],
            "note": "relocated section to \(toId)"
        ]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        var paths: [URL] = []
        
        if let fromId = operation["from_id"] as? String,
            let path = try context.brain.notePath(db, fromId) {
            paths.append(path)
        }
        
        if let toId = operation["to_id"] as? String, let path = try context.brain.notePath(db, toId) {
            paths.append(path)
        }
        
        return paths
    }
    
    // MARK: - Private
}
