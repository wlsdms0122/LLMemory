//
//  LookupEntitiesOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct LookupEntitiesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String?, Int)
    let name: String?
    let limit: Int

    // MARK: - Initializer
    init(name: String?, limit: Int) {
        self.name = name
        self.limit = limit
    }

    // MARK: - Public
    func execute(_ db: Database) throws -> [EntityHit] {
        let sql: String
        let arguments: [ValueConvertible?]

        if let name {
            sql = """
                SELECT e.entity, e.note_id, n.title, n.summary, \(EntityHit.usageSQL)
                FROM note_entities e JOIN notes n ON n.id = e.note_id JOIN note_usage u ON u.note_id = e.note_id
                WHERE e.entity = ? ORDER BY last_seen_at DESC, e.note_id ASC LIMIT ?
                """
            arguments = [name, limit]
        } else {
            sql = """
                SELECT e.entity, e.note_id, n.title, n.summary, \(EntityHit.usageSQL)
                FROM note_entities e JOIN notes n ON n.id = e.note_id JOIN note_usage u ON u.note_id = e.note_id
                ORDER BY last_seen_at DESC, e.entity ASC, e.note_id ASC LIMIT ?
                """
            arguments = [limit]
        }

        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments))
            .map { row in
                EntityHit(
                    entity: row["entity"],
                    noteId: row["note_id"],
                    lastSeenAt: row["last_seen_at"] as Int? ?? 0,
                    hitCount: row["hit_count"] as Int? ?? 0,
                    title: row["title"] as String?,
                    summary: row["summary"] as String?
                )
            }
    }

    // MARK: - Private
}
