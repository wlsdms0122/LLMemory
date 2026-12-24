//
//  DeleteReadingCostOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import SQLiteKit

struct DeleteReadingCostOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_reading_costs WHERE note_id = ?", arguments: [noteId])
    }
    
    // MARK: - Private
}
