//
//  PruneRemindersOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

struct PruneRemindersOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = Int
    let before: Int
    
    // MARK: - Initializer
    init(before: Int) {
        self.before = before
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try db.execute(sql: "DELETE FROM reminders WHERE at < ?", arguments: [before])
        
        return db.changesCount
    }
    
    // MARK: - Private
}
