//
//  CountNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct CountNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Bool?
    let stale: Bool?
    
    // MARK: - Initializer
    init(stale: Bool? = nil) {
        self.stale = stale
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        let condition = switch stale {
        case .none: ""
        case .some(true): " WHERE \(Policy.stale(""))"
        case .some(false): " WHERE \(Policy.fresh(""))"
        }
        
        return try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM notes\(condition)") ?? 0
    }
    
    // MARK: - Private
}
