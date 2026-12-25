//
//  DropNoteFTSOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Removes a note's search rows. It comes before the note's own row changes, which says where they are.
struct DropNoteFTSOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String

    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        for entry in try FetchNoteFTSEntriesOperation(noteId: noteId).execute(db) {
            try db.execute(sql: "DELETE FROM notes_fts WHERE rowid = ?", arguments: [entry])
        }
    }

    // MARK: - Private
}
