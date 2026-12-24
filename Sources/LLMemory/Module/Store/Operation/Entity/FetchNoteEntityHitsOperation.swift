//
//  FetchNoteEntityHitsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchNoteEntityHitsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String

    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }

    // MARK: - Public
    func execute(_ db: Database) throws -> [(entity: String, hits: Int)] {
        try Row.fetchAll(
            db,
            sql: "SELECT entity, hit_count FROM entity_index WHERE note_id = ?",
            arguments: [noteId]
        )
            .map { row in (entity: row["entity"], hits: row["hit_count"]) }
    }

    // MARK: - Private
}
