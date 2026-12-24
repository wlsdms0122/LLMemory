//
//  EntityExistsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct EntityExistsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let entity: String
    
    // MARK: - Initializer
    init(entity: String) {
        self.entity = entity
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Bool {
        try Int.fetchOne(
            db,
            sql: "SELECT 1 FROM entity_index WHERE entity = ? AND \(Policy.present("note_id")) LIMIT 1",
            arguments: [entity]
        ) != nil
    }
    
    // MARK: - Private
}
