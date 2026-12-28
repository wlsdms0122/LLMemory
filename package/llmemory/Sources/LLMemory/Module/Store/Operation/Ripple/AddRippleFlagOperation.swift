//
//  AddRippleFlagOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct AddRippleFlagOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String, Int)
    let noteId: String
    let kind: String
    let reason: String
    let now: Int
    
    // MARK: - Initializer
    init(noteId: String, kind: String, reason: String, now: Int) {
        self.noteId = noteId
        self.kind = kind
        self.reason = reason
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        let reason = self.reason.unicodeScalarPrefix(200)
        let isRaised = try Row.fetchOne(
            db,
            sql: "SELECT 1 FROM ripple_flags WHERE note_id = ? AND flag = ?",
            arguments: [noteId, kind]
        ) != nil
        
        try db.execute(sql: """
            INSERT INTO ripple_flags (note_id, flag, reason, created_at) VALUES (?, ?, ?, ?)
            ON CONFLICT(note_id, flag) DO UPDATE SET reason = excluded.reason
            """, arguments: [noteId, kind, reason, now])
        
        if !isRaised {
            try db.execute(sql: """
                INSERT INTO note_events (note_id, kind, reason, at)
                VALUES (?, ?, ?, ?)
                """, arguments: [noteId, "flagged", "\(kind): \(reason)", now])
        }
    }
    
    // MARK: - Private
}
