//
//  FetchNoteAnchorOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// The title of one note, read as the anchor for neighbor scoring. Nil when no note has this id. The caller works out
/// where the body lives from the id, so the store does not derive a location.
struct FetchNoteAnchorOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let nid: String
    
    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> String? {
        try String.fetchOne(db, sql: "SELECT title FROM notes WHERE id = ?", arguments: [nid])
    }
    
    // MARK: - Private
}
