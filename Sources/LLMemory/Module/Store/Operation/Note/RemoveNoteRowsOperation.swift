//
//  RemoveNoteRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Flags the notes that cite this one, then removes its catalog rows. The note file is not moved here because a
/// transaction rolls back and a moved file does not. Callers trash the file, where they can compensate if the commit
/// does not land.
struct RemoveNoteRowsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, Int)
    let nid: String
    // The reason recorded when the citing notes are flagged. It is what they read when they look.
    let flagReason: String
    let now: Int
    
    // MARK: - Initializer
    init(nid: String, flagReason: String, now: Int) {
        self.nid = nid
        self.flagReason = flagReason
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        // Flagged first: the referrers are read through the row that the deletes
        // below are about to take away.
        _ = try FlagInboundReferrersOperation(
            targetId: nid,
            reason: flagReason,
            now: now
        ).execute(db)
        
        try DeleteNoteIdentityOperation(nid: nid).execute(db)
        try DeleteNoteRippleFlagsOperation(noteId: nid).execute(db)
    }
    
    // MARK: - Private
}
