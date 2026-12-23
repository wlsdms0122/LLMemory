//
//  RenameTagHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct RenameTagHandler: OperationHandling {
    // MARK: - Property
    let writesNotes = true
    let schema = OperationSchema(
        summary: "rename a tag across all notes",
        fields: [
            .required("from_tag", role: .text, "current tag; must exist (in vocab or in use)"),
            .required("to_tag", role: .text, "new tag (lowercase + [a-z0-9-])"),
            .optional("add_alias", "boolean; if true, persist from_tag → to_tag as a vocab alias")
        ],
        example: ##"{"op":"rename_tag","from_tag":"oldtag","to_tag":"newtag","add_alias":true}"##
    )
    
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
        let fromTag = op["from_tag"] as! String
        let toTag = op["to_tag"] as! String
        
        if fromTag == toTag { return "from_tag equals to_tag" }
        
        let nsToTag = toTag as NSString
        
        if OperationVocabulary.tagRegex.firstMatch(
            in: toTag,
            range: NSRange(location: 0, length: nsToTag.length)
        ) == nil {
            return "invalid to_tag format: \(toTag)"
        }
        
        let exists = try TagVocabExistsOperation(tag: fromTag).execute(db)
            || (try TagInUseOperation(tag: fromTag).execute(db))
        
        if !exists { return "unknown from_tag: \(fromTag)" }
        
        let canonical = try CanonicalizeTagOperation(tag: toTag).execute(db)
        
        if canonical != toTag && canonical != fromTag {
            return "to_tag '\(toTag)' is an alias of '\(canonical)' — rename to '\(canonical)' or drop the alias first"
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let fromTag = op["from_tag"] as! String
        let toTag = op["to_tag"] as! String
        let addAlias = (op["add_alias"] as? Bool) ?? false
        let now = context.now
        let affectedIds = try FetchNotesWithTagOperation(tag: fromTag).execute(db)
        
        for noteId in affectedIds {
            guard let path = try context.brain.notePath(db, noteId),
                FileManager.default.fileExists(atPath: path.path)
            else {
                throw OperationError.noteFileMissing(op: "rename_tag", id: noteId)
            }
            
            var (doc, body) = try noteFile.parse(at: path)
            var newTags: [String] = []
            var replaced = false
            
            for tag in doc.tags {
                if tag == fromTag && !replaced {
                    newTags.append(toTag)
                    replaced = true
                } else if tag == toTag {
                    continue
                } else {
                    newTags.append(tag)
                }
            }
            
            doc.tags = newTags
            
            try (frontmatter.dump(doc) + body).write(
                to: path,
                atomically: true,
                encoding: .utf8
            )
        }
        
        try EnsureTagOperation(tag: toTag, now: now).execute(db)
        try DropTagAliasClaimOperation(alias: toTag).execute(db)
        
        // The rewritten files are the truth now — reproject each note so
        // tags, content_hash and FTS follow the rename, same as every
        // other file-rewriting handler. Retirement must come after: the
        // vocab delete is FK-blocked until reprojection clears the old
        // tag's rows.
        for noteId in affectedIds {
            guard let path = try context.brain.notePath(db, noteId) else { continue }
            
            try noteIndexer.reindex(db, context.brain, file: path)
        }
        
        if addAlias {
            try AddTagAliasOperation(alias: fromTag, canonical: toTag, now: now).execute(db)
        }
        
        try RetireTagOperation(tag: fromTag, successor: toTag).execute(db)
        
        let note = "renamed tag \(fromTag) -> \(toTag) (\(affectedIds.count) notes)"
            + (addAlias ? " + alias" : "")
        
        return ["status": "ok", "ids": affectedIds, "note": note]
    }
    
    func touches(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] {
        let ids = try FetchNotesWithTagOperation(tag: op["from_tag"] as! String).execute(db)
        
        return try ids.compactMap { noteId in try context.brain.notePath(db, noteId) }
    }
    
    // MARK: - Private
}
