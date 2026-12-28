//
//  NoteExistence.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Whether an id names a note.
struct NoteExistence {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// Whether a note or a file is at the id already.
    func isTaken(_ nid: String, context: HandlerContext, db: StoreTransaction) throws -> Bool {
        if try NoteExistsOperation(nid: nid).execute(db) { return true }
        
        // A file there is that note's, though it was not read yet.
        return try NoteFile().isPresent(at: context.brain.layout.file(forId: nid))
    }
    
    func rejectionForUnknown(_ nid: String, db: StoreTransaction) throws -> String? {
        try NoteExistsOperation(nid: nid).execute(db) ? nil : "unknown id: \(nid)"
    }
    
    /// Whether an operation may end the note. One that is away can be ended too, unless a file is back at its place that
    /// was not read yet.
    func rejectionForEnding(
        _ nid: String,
        context: HandlerContext,
        db: StoreTransaction
    ) throws -> String? {
        if try NoteIdentityExistsOperation(nid: nid).execute(db),
            try !NoteFile().isPresent(at: context.brain.layout.file(forId: nid)) {
            return nil
        }
        
        return try rejectionForUnknown(nid, db: db)
    }
    
    // MARK: - Private
}
