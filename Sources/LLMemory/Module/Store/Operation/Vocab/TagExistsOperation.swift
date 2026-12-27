//
//  TagExistsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Whether a note has the tag, or an earlier name stands for it.
struct TagExistsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let tag: String
    
    // MARK: - Initializer
    init(tag: String) {
        self.tag = tag
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Bool {
        try Int.fetchOne(
            db,
            sql: "SELECT 1 FROM tags WHERE tag = ? UNION ALL SELECT 1 FROM tag_aliases WHERE canonical = ? LIMIT 1",
            arguments: [tag, tag]
        ) != nil
    }
    
    // MARK: - Private
}
