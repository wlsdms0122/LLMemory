//
//  FetchEntityHitsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchEntityHitsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = ([String], Int)
    let entities: [String]
    let limitPerEntity: Int

    // MARK: - Initializer
    init(entities: [String], limitPerEntity: Int = 5) {
        self.entities = entities
        self.limitPerEntity = limitPerEntity
    }

    // MARK: - Public
    func execute(_ db: Database) throws -> [EntityHit] {
        guard !entities.isEmpty else { return [] }

        var hits: [EntityHit] = []

        for entity in entities where !entity.isEmpty {
            let sql = """
                SELECT e.note_id, \(EntityHit.usageSQL), n.title, n.summary
                FROM note_entities e JOIN notes n ON n.id = e.note_id JOIN note_usage u ON u.note_id = e.note_id
                WHERE e.entity = ? AND \(Policy.fresh())
                ORDER BY last_seen_at DESC, e.note_id ASC LIMIT ?
                """

            let rows = try Row.fetchAll(db, sql: sql, arguments: [entity, limitPerEntity])

            for row in rows {
                hits.append(
                    EntityHit(
                        entity: entity,
                        noteId: row["note_id"],
                        lastSeenAt: row["last_seen_at"] as Int? ?? 0,
                        hitCount: row["hit_count"] as Int? ?? 0,
                        title: row["title"] as String?,
                        summary: row["summary"] as String?
                    )
                )
            }
        }

        return hits
    }

    // MARK: - Private
}
