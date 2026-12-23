//
//  FetchNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// Note ids in id order, narrowed to the stale or the fresh ones when asked.
struct FetchNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Bool?
    let stale: Bool?
    
    // MARK: - Initializer
    init(stale: Bool? = nil) {
        self.stale = stale
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        let condition = switch stale {
        case .none: ""
        case .some(true): " WHERE \(Policy.stale(""))"
        case .some(false): " WHERE \(Policy.fresh(""))"
        }
        
        return try String.fetchAll(db, sql: "SELECT id FROM notes\(condition) ORDER BY id")
    }
    
    // MARK: - Private
}
