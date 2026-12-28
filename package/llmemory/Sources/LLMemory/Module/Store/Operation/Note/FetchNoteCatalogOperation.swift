//
//  FetchNoteCatalogOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchNoteCatalogOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [String]
    let ids: [String]
    
    // MARK: - Initializer
    init(ids: [String]) {
        self.ids = ids
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String: CatalogNote] {
        guard !ids.isEmpty else { return [:] }
        
        let placeholders = ids.map { _ in "?" }.joined(separator: ",")
        let rows = try Row.fetchAll(db, sql: """
            SELECT n.id, n.title, n.summary, n.priority,
                   COALESCE(u.hit_count, 0) AS hit_count,
                   i.created_at, i.edited_at
            FROM notes n JOIN note_identities i ON i.id = n.id LEFT JOIN note_usage u ON u.note_id = n.id
            WHERE n.id IN (\(placeholders))
            """, arguments: Arguments(ids))
        var catalog: [String: CatalogNote] = [:]
        
        for row in rows {
            catalog[row["id"] as String] = CatalogNote(
                id: row["id"],
                title: row["title"],
                summary: row["summary"] as String?,
                priority: row["priority"],
                hitCount: row["hit_count"] as Int? ?? 0,
                createdAt: row["created_at"],
                editedAt: row["edited_at"]
            )
        }
        
        return catalog
    }
    
    // MARK: - Private
}
