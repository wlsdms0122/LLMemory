//
//  MergeNotesHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct MergeNotesHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "merge several notes into one (existing) target; from_ids are deleted and their links go to it. A text that cites one of them is left as it is, so mend it in the same request",
        fields: [
            .required("into_id", role: .noteId, "target note id; must exist (pre-create with create_note in the same txn for fresh umbrella)"),
            .required("from_ids", role: .noteIdList, "non-empty list of note ids to merge in; must not include into_id"),
            .required("merged_content", role: .text, "full body for the merged note (replaces target body)"),
            .required("summary", role: .text, "new summary for the merged note, of \(SummaryLongRule.limit) characters or fewer"),
            .required("tags", "non-empty tag list for the merged note"),
            .optional("title", role: .text, "override title; defaults to existing or into_id"),
            .optional("priority", role: .text, "'eager' | 'lazy'; eager has cap"),
            .optional("source", "string or list of source refs. Local absolute paths are drift-tracked; URLs/dates/relative refs kept as provenance only.")
        ],
        example: ##"{"op":"merge_notes","into_id":"umbrella","from_ids":["a","b"],"merged_content":"...","summary":"...","tags":["persona"]}"##
    )
    
    private let composer = NoteComposer()
    private let noteExistence = NoteExistence()
    private let sourceInput = NoteSourceInput()
    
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
        let intoId = op["into_id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(intoId, db: db) {
            return "merge_notes.into_id must be an *existing* note id (or one created earlier in this transaction): '\(intoId)'. To merge into a fresh umbrella note, prepend a `create_note` op with the same id, then merge. (\(rejection))"
        }
        
        guard let fromIds = op["from_ids"] as? [Any], !fromIds.isEmpty else {
            return "from_ids must be non-empty list"
        }
        
        let fromStrings = fromIds.compactMap { id in id as? String }
        
        if fromStrings.contains(intoId) {
            return "into_id cannot also be in from_ids: \(intoId)"
        }
        
        for fromId in fromStrings {
            if let rejection = try noteExistence.rejectionForEnding(fromId, context: context, db: db) {
                return "from_ids: \(rejection)"
            }
        }
        
        guard let tags = op["tags"] as? [Any], !tags.isEmpty else {
            return "tags must be non-empty list"
        }
        
        if let rejection = sourceInput.sourceInputError(op["source"]) { return rejection }
        
        do {
            var probe = FrontmatterDocument()
            
            try composer.mergeFields(
                &probe,
                op.filter { entry in ["title", "summary", "tags", "priority"].contains(entry.key) }
            )
            _ = try frontmatter.dump(probe)
        } catch {
            return "\(error)"
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let intoId = op["into_id"] as! String
        let fromIds = (op["from_ids"] as? [Any])?.compactMap { id in id as? String } ?? []
        
        guard let intoPath = try context.brain.notePath(db, intoId),
            FileManager.default.fileExists(atPath: intoPath.path)
        else {
            throw OperationError.noteFileMissing(op: "merge_notes", id: intoId)
        }
        
        var (intoDoc, _) = try noteFile.parse(at: intoPath)
        intoDoc.title = (op["title"] as? String)
            ?? (intoDoc.title.isEmpty ? intoId : intoDoc.title)
        intoDoc.tags = try composer.canonicalTags(
            db,
            (op["tags"] as? [Any])?.compactMap { tag in tag as? String } ?? []
        )
        intoDoc.summary = (op["summary"] as? String) ?? intoDoc.summary
        
        if let priority = op["priority"] as? String { intoDoc.priority = priority }
        
        if op["source"] != nil {
            intoDoc.source = try sourceInput.finalizeSource(op["source"])
        }
        
        let body = composer.wholeText(op["merged_content"] as? String ?? "")
        var fromPaths: [URL] = []
        
        for fromId in fromIds {
            if let path = try context.brain.notePath(db, fromId),
                FileManager.default.fileExists(atPath: path.path) {
                let (fromDoc, _) = try noteFile.parse(at: path)
                
                intoDoc.governs += fromDoc.governs.filter { action in !intoDoc.governs.contains(action) }
                fromPaths.append(path)
            }
        }
        
        let now = context.now
        
        try (frontmatter.dump(intoDoc) + body).write(
            to: intoPath,
            atomically: true,
            encoding: .utf8
        )
        try noteIndexer.reindex(db, context.brain, file: intoPath)
        try StampNoteLifecycleOperation(noteId: intoId, now: now, isNew: false).execute(db)
        
        for fromId in fromIds {
            _ = try FlagInboundReferrersOperation(
                targetId: fromId,
                reason: "merged into \(intoId)",
                now: now
            ).execute(db)
            try LinkWriter(plasticity: LinkPlasticity(context.brain.genes))
                .redirect(db, from: fromId, into: intoId, at: now)
            try ReadingLedger(context.brain).redirect(db, from: fromId, into: intoId, at: now)
            try AbsorbNoteArtifactsForMergeOperation(from: fromId, into: intoId).execute(db)
            try DeleteNoteIdentityOperation(nid: fromId).execute(db)
        }
        
        try SyncNoteEnrichOperation(noteId: intoId).execute(db)
        
        for path in fromPaths {
            try Trash(layout: context.brain.layout).file(path, reason: "merged into \(intoId)", now: now)
        }
        
        return [
            "status": "ok",
            "path": intoPath.path,
            "ids": [intoId],
            "note": "merged \(fromIds.count) into \(intoId)"
        ]
    }
    
    func ends(_ op: [String: Any]) -> [String] {
        (op["from_ids"] as? [Any])?.compactMap { id in id as? String } ?? []
    }
    
    func touches(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        var paths: [URL] = []
        
        if let intoId = op["into_id"] as? String, let path = try context.brain.notePath(db, intoId) {
            paths.append(path)
        }
        
        let fromIds = (op["from_ids"] as? [Any])?.compactMap { id in id as? String } ?? []
        
        for fromId in fromIds {
            if let path = try context.brain.notePath(db, fromId) {
                paths.append(path)
                
                if let trashPath = Trash(layout: context.brain.layout).destination(of: path) { paths.append(trashPath) }
            }
        }
        
        return paths
    }
    
    // MARK: - Private
}
