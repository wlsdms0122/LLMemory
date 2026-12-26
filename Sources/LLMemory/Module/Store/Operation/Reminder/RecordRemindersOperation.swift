//
//  RecordRemindersOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import SQLiteKit

/// Dates the notes a session was given.
struct RecordRemindersOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = ([String], String, Int)
    let noteIds: [String]
    let label: String
    let now: Int
    
    // MARK: - Initializer
    init(noteIds: [String], label: String, now: Int) {
        self.noteIds = noteIds
        self.label = label
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        for noteId in noteIds {
            try db.execute(sql: """
                INSERT INTO reminders (label, recorded_id, at) VALUES (?, ?, ?)
                ON CONFLICT(label, recorded_id) DO UPDATE SET at = MAX(at, excluded.at)
                """, arguments: [label, noteId, now])
        }
    }
    
    // MARK: - Private
}
