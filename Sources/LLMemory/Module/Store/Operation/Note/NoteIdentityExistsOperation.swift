//
//  NoteIdentityExistsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Whether anything is kept under an id, for a note that is there or for one whose file is away.
struct NoteIdentityExistsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    
    let nid: String
    
    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Bool {
        try Int.fetchOne(db, sql: "SELECT 1 FROM note_identities WHERE id = ?", arguments: [nid]) != nil
    }
    
    // MARK: - Private
}
