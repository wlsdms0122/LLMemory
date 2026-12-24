//
//  ReparentNoteArtifactsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct ReparentNoteArtifactsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let from: String
    let to: String

    private let artifactPolicy = NoteArtifactPolicy()

    // MARK: - Initializer
    init(from: String, to: String) {
        self.from = from
        self.to = to
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        guard self.from != to else { return }
        
        for table in NoteArtifactPolicy.identityTables + NoteArtifactPolicy.historyTables {
            try db.execute(sql: "DELETE FROM \(table) WHERE note_id = ?", arguments: [to])
            try db.execute(
                sql: "UPDATE \(table) SET note_id = ? WHERE note_id = ?",
                arguments: [to, self.from]
            )
        }
        
        try db.execute(
            sql: "UPDATE retrieval_hits SET note_id = ? WHERE note_id = ? AND note_ended = 0",
            arguments: [to, self.from]
        )
        
        try artifactPolicy.moveAuthoredLinks(db, from: self.from, to: to)
    }

    // MARK: - Private
}
