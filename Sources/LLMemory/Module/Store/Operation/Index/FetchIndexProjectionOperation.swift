//
//  FetchIndexProjectionOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchIndexProjectionOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> IndexProjection {
        let tagsByNote = try Row.fetchAll(db, sql: "SELECT note_id, tag FROM tags")
            .reduce(into: [String: Set<String>]()) { tags, row in
                tags[row["note_id"], default: []].insert(row["tag"])
            }
        let extraByNote = try Row.fetchAll(db, sql: "SELECT note_id, key, value FROM note_extra")
            .reduce(into: [String: [String: String]]()) { extra, row in
                extra[row["note_id"], default: [:]][row["key"]] = row["value"]
            }
        let actionsByNote = try Row.fetchAll(db, sql: "SELECT note_id, action FROM note_actions")
            .reduce(into: [String: Set<String>]()) { actions, row in
                actions[row["note_id"], default: []].insert(row["action"])
            }
        let links = try Row.fetchAll(db, sql: "SELECT src, dst, kind FROM note_links")
            .map { row in IndexedLink(source: row["src"], destination: row["dst"], kind: row["kind"]) }
        
        return IndexProjection(
            tagsByNote: tagsByNote,
            extraByNote: extraByNote,
            actionsByNote: actionsByNote,
            ftsIds: Set(try String.fetchAll(db, sql: "SELECT DISTINCT e.note_id FROM note_entries e JOIN notes_fts f ON f.rowid = e.id")),
            ftsHeadIds: Set(try String.fetchAll(db, sql: "SELECT e.note_id FROM note_entries e JOIN notes_fts f ON f.rowid = e.id WHERE e.section = ''")),
            links: links,
            identities: Set(try String.fetchAll(db, sql: "SELECT id FROM note_identities"))
        )
    }
    
    // MARK: - Private
}
