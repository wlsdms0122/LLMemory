//
//  DeleteNoteIdentityOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Takes away a note, there or away, with everything that is kept of it.
struct DeleteNoteIdentityOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    let nid: String

    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_identities WHERE id = ?", arguments: [nid])
        try db.execute(sql: "UPDATE retrieval_hits SET note_ended = 1 WHERE note_id = ?", arguments: [nid])
        try db.execute(sql: "DELETE FROM notes_fts WHERE id = ?", arguments: [nid])
    }

    // MARK: - Private
}
