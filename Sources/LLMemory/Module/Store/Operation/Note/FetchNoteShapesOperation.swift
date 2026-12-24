//
//  FetchNoteShapesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import SQLiteKit

struct FetchNoteShapesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Void
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [NoteShape] {
        try Row.fetchAll(db, sql: "SELECT id, title, word_count, section_count FROM notes ORDER BY id").map { row in
            NoteShape(
                id: row["id"],
                title: row["title"],
                wordCount: row["word_count"] as Int? ?? 0,
                sectionCount: row["section_count"] as Int? ?? 0
            )
        }
    }
    
    // MARK: - Private
}
