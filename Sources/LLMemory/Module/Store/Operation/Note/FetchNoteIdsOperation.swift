//
//  FetchNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Note ids in id order, narrowed to the stale or the fresh ones when asked.
struct FetchNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (Bool?, String?)
    let stale: Bool?
    let priority: String?
    
    // MARK: - Initializer
    init(stale: Bool? = nil, priority: String? = nil) {
        self.stale = stale
        self.priority = priority
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        var conditions: [String] = []
        if let stale { conditions.append(stale ? Policy.stale("") : Policy.fresh("")) }
        if priority != nil { conditions.append("priority = ?") }
        
        let filter = conditions.isEmpty ? "" : " WHERE \(conditions.joined(separator: " AND "))"
        let arguments: [ValueConvertible?] = priority.map { priority in [priority] } ?? []
        
        return try String.fetchAll(db, sql: "SELECT id FROM notes\(filter) ORDER BY id", arguments: Arguments(arguments))
    }
    
    // MARK: - Private
}
