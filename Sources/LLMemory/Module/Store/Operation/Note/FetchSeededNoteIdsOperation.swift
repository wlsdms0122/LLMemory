//
//  FetchSeededNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Returns the ids of notes marked `seed = 1`, sorted by id. `update` needs them to find ids that a release no longer
/// ships, which walking the shipped list alone cannot reveal.
struct FetchSeededNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: "SELECT id FROM notes WHERE seed = 1 ORDER BY id")
    }
    
    // MARK: - Private
}
