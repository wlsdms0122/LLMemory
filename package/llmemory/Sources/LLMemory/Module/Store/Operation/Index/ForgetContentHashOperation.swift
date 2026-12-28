//
//  ForgetContentHashOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

/// Has the next reading take up a note's file whatever it holds then.
struct ForgetContentHashOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "UPDATE notes SET content_hash = '' WHERE id = ?", arguments: [noteId])
    }
    
    // MARK: - Private
}
