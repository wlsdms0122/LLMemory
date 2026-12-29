//
//  FetchNoteFlagsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation
import SQLiteKit

struct FetchNoteFlagsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [(kind: String, reason: String?)] {
        try Row.fetchAll(
            db,
            sql: "SELECT flag, reason FROM ripple_flags WHERE note_id = ? ORDER BY flag",
            arguments: [noteId]
        ).map { row in (row["flag"], row["reason"] as String?) }
    }
    
    // MARK: - Private
}
