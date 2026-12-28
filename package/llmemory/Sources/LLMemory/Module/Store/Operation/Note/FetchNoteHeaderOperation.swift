//
//  FetchNoteHeaderOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Reads the catalog text that, together with the note's body, a search projection is built from.
struct FetchNoteHeaderOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> (title: String, summary: String?)? {
        guard let row = try Row.fetchOne(
            db,
            sql: "SELECT title, summary FROM notes WHERE id = ?",
            arguments: [noteId]
        )
        else {
            return nil
        }
        
        return (title: row["title"], summary: row["summary"] as String?)
    }
    
    // MARK: - Private
}
