//
//  FetchIndexedNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// The notes the search index has words of. A note that is not among them is a defect.
struct FetchIndexedNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: "SELECT DISTINCT e.note_id FROM note_entries e JOIN notes_fts f ON f.rowid = e.id")
    }
    
    // MARK: - Private
}
