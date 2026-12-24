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
        opLabel: String,
        now: Int
    ) throws {
        try RecordNoteLifecycleEventOperation(nid: nid, kind: "edited", reason: opLabel, now: now).execute(db)
    }
    
    // MARK: - Private
}
