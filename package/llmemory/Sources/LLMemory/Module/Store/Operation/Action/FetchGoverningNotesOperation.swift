//
//  FetchGoverningNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The notes that name any of the actions and are not stale, by id.
struct FetchGoverningNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [String]
    let actions: [String]
    
    // MARK: - Initializer
    init(actions: [String]) {
        self.actions = actions
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [GoverningNote] {
        let names = Set(actions).sorted()
        let placeholders = names.map { _ in "?" }.joined(separator: ",")
        
        return try Row.fetchAll(db, sql: """
            SELECT n.id, n.title, n.summary FROM notes n
            WHERE \(Policy.fresh())
              AND EXISTS (SELECT 1 FROM note_actions a WHERE a.note_id = n.id AND a.action IN (\(placeholders)))
            ORDER BY n.id
            """, arguments: Arguments(names)).map { row in
            GoverningNote(id: row["id"], title: row["title"], summary: row["summary"] as String? ?? "")
        }
    }
    
    // MARK: - Private
}
