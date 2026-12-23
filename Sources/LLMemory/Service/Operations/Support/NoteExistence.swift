//
//  NoteExistence.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

// Whether an id names a note, counting the ones this batch is about to create.
// A batch is one transaction, so an op may refer to a note an earlier op in the
// same payload creates — the catalog alone would call that unknown.
struct NoteExistence {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    
    // Whether an id is already taken — by the catalog, or by an op earlier in
    // this batch. Asking `state.ids` alone is the shape that let `migrate_note`
    // move a note onto an id another op had just created, with no file and no
    // row left to say the second note ever existed.
    func isTaken(_ nid: String, context: HandlerContext, db: StoreTransaction) throws -> Bool {
        if context.inFlightIds.contains(nid) { return true }
        if context.removedIds.contains(nid) { return false }
        if try NoteExistsOperation(nid: nid).execute(db) { return true }
        
        // A file there is that note's, though it was not read yet.
        return try NoteFile().isPresent(at: context.brain.layout.file(forId: nid))
    }

    func rejectionForUnknown(
        _ nid: String,
        context: HandlerContext,
        db: StoreTransaction
    ) throws -> String? {
        if context.inFlightIds.contains(nid) { return nil }
        if context.removedIds.contains(nid) { return "unknown id: \(nid)" }
        if try NoteExistsOperation(nid: nid).execute(db) { return nil }
        
        return "unknown id: \(nid)"
    }
    
    // MARK: - Private
}
