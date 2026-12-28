//
//  NoteWriteBookkeeper.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Leaves the lifecycle event that says what an operation did to a note.
struct NoteWriteBookkeeper {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func recordEdit(
        _ db: StoreTransaction,
        nid: String,
        operationLabel: String,
        now: Int
    ) throws {
        try RecordNoteEventOperation(nid: nid, kind: "edited", reason: operationLabel, now: now).execute(db)
    }
    
    // MARK: - Private
}
