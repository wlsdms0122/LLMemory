//
//  FetchFragmentationRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchFragmentationRowsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [FragmentationRow] {
        try Row.fetchAll(db, sql: """
            SELECT n.id,
                   (SELECT COUNT(*) FROM note_entities WHERE note_id = n.id) AS ent_n,
                   (SELECT COUNT(*) FROM tags WHERE note_id = n.id) AS tag_n
            FROM notes n
            WHERE \(Policy.notEager())
            """).map { row in
            FragmentationRow(
                nid: row["id"],
                entN: row["ent_n"] as Int? ?? 0,
                tagN: row["tag_n"] as Int? ?? 0
            )
        }
    }
    
    // MARK: - Private
}
