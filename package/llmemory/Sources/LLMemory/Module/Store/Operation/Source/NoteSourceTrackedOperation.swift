//
//  NoteSourceTrackedOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct NoteSourceTrackedOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let nid: String
    
    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Bool {
        try Int.fetchOne(
            db,
            sql: "SELECT 1 FROM note_source WHERE note_id = ?",
            arguments: [nid]
        ) != nil
    }
    
    // MARK: - Private
}
