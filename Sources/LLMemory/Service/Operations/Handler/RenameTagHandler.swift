//
//  RenameTagHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RenameTagHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "rename a tag across all notes",
        fields: [
            .required("from_tag", role: .text, "current tag; must be on a note or have an alias"),
            .required("to_tag", role: .text, "new tag (lowercase + [a-z0-9-])"),
            .optional("add_alias", "boolean; if true, persist from_tag → to_tag as an alias")
        ],
        example: ##"{"op":"rename_tag","from_tag":"oldtag","to_tag":"newtag","add_alias":true}"##
    )
    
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
        let fromTag = try operation.text("from_tag")
        let toTag = try operation.text("to_tag")
        
        if fromTag == toTag { return "from_tag equals to_tag" }
        
        let nsToTag = toTag as NSString
        
        if OperationVocabulary.tagRegex.firstMatch(
            in: toTag,
            range: NSRange(location: 0, length: nsToTag.length)
        ) == nil {
            return "invalid to_tag format: \(toTag)"
        }
        
        if try !TagExistsOperation(tag: fromTag).execute(db) { return "unknown from_tag: \(fromTag)" }
        
        let canonical = try CanonicalizeTagOperation(tag: toTag).execute(db)
        
        if canonical != toTag && canonical != fromTag {
            return "to_tag '\(toTag)' is an alias of '\(canonical)'. Rename to '\(canonical)' or drop the alias first"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let fromTag = try operation.text("from_tag")
        let toTag = try operation.text("to_tag")
        let addAlias = (operation["add_alias"] as? Bool) ?? false
        let affectedIds = try FetchNotesWithTagOperation(tag: fromTag).execute(db)
        
        for noteId in affectedIds {
            guard let path = try context.brain.notePath(db, noteId),
                FileManager.default.fileExists(atPath: path.path)
            else {
                throw OperationError.noteFileMissing(operation: "rename_tag", id: noteId)
            }
            
            var (document, body) = try noteFile.parse(at: path)
            var newTags: [String] = []
            var replaced = false
            
            for tag in document.tags {
                if tag == fromTag && !replaced {
                    newTags.append(toTag)
                    replaced = true
                } else if tag == toTag {
                    continue
                } else {
                    newTags.append(tag)
                }
            }
            
            document.tags = newTags
            
            try context.brain.layout.writer.write(frontmatter.dump(document) + body, to: path)
        }
        
        try DropTagAliasClaimOperation(alias: toTag).execute(db)
        
        for noteId in affectedIds {
            guard let path = try context.brain.notePath(db, noteId) else { continue }
            
            try noteIndexer.reindex(db, context.brain, file: path, change: .renaming, at: context.now)
        }
        
        if addAlias {
            try AddTagAliasOperation(alias: fromTag, canonical: toTag).execute(db)
        }
        
        try RetireTagOperation(tag: fromTag, successor: toTag).execute(db)
        
        let note = "renamed tag \(fromTag) -> \(toTag) (\(affectedIds.count) notes)"
            + (addAlias ? " + alias" : "")
        
        return ["status": "ok", "ids": affectedIds, "note": note]
    }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        let ids = try FetchNotesWithTagOperation(tag: try operation.text("from_tag")).execute(db)
        
        return try ids.compactMap { noteId in try context.brain.notePath(db, noteId) }
    }
    
    // MARK: - Private
}
