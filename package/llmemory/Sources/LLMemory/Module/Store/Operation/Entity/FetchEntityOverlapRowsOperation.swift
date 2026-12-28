//
//  FetchEntityOverlapRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// The fresh notes that name an entity this one names, with how many they share.
struct FetchEntityOverlapRowsOperation: StoreReadOperation {
    struct EntityOverlap {
        // MARK: - Property
        let id: String
        let title: String
        let summary: String?
        let intersection: Int
        let size: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    typealias Parameter = String
    let nid: String
    
    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [EntityOverlap] {
        try Row.fetchAll(db, sql: """
            SELECT n.id, n.title, n.summary, COUNT(*) AS inter,
                   (SELECT COUNT(*) FROM note_entities WHERE note_id = n.id) AS sz
            FROM note_entities e1
            JOIN note_entities e2 ON e2.entity = e1.entity
            JOIN notes n ON n.id = e2.note_id
            WHERE e1.note_id = ? AND n.id != ? AND \(Policy.surface())
            GROUP BY n.id
            """, arguments: [nid, nid]).map { row in
            EntityOverlap(
                id: row["id"],
                title: row["title"],
                summary: row["summary"] as String?,
                intersection: row["inter"] as Int? ?? 0,
                size: row["sz"] as Int? ?? 0
            )
        }
    }
    
    // MARK: - Private
}
