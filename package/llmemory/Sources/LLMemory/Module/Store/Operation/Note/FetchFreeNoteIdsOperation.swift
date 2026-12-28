//
//  FetchFreeNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// Fresh notes that are neither locked nor held to a template.
struct FetchFreeNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(
            db,
            sql: "SELECT id FROM notes WHERE \(Policy.all(Policy.surface(""), Policy.forgetExempt(""))) ORDER BY id"
        )
    }
    
    // MARK: - Private
}
