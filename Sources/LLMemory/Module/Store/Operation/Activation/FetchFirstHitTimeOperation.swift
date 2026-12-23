//
//  FetchFirstHitTimeOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct FetchFirstHitTimeOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let command: String
    
    // MARK: - Initializer
    init(command: String) {
        self.command = command
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int? {
        try Int.fetchOne(
            db,
            sql: "SELECT MIN(surfaced_at) FROM retrieval_hits WHERE cmd = ?",
            arguments: [command]
        )
    }
    
    // MARK: - Private
}
