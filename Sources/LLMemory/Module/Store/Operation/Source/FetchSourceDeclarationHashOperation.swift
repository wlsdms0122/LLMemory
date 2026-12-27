//
//  FetchSourceDeclarationHashOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchSourceDeclarationHashOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> String? {
        try String.fetchOne(db, sql: "SELECT decl_hash FROM note_source WHERE note_id = ?", arguments: [noteId])
    }
    
    // MARK: - Private
}
