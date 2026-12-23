//
//  NoteLockedOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLite

struct NoteLockedOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let nid: String

    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }

    // MARK: - Public
    func execute(_ db: Database) throws -> Bool {
        try Int.fetchOne(
            db,
            sql: "SELECT locked FROM notes WHERE id = ?",
            arguments: [nid]
        ) == 1
    }

    // MARK: - Private
}
