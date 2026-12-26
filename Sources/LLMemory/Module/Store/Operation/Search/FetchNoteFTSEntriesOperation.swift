//
//  FetchNoteFTSEntriesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Foundation
import SQLiteKit

/// The rowids of a note's search rows, the head first. The index has no key for a note, so its head is looked for by its
/// title, and the rows of its sections follow it one by one, as `IndexNoteFTSOperation` writes them. Every row is read
/// only when the title does not lead to the head. A note that has no row of its own has none here.
struct FetchNoteFTSEntriesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    init(noteId: String) {
        self.noteId = noteId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [Int] {
        guard let title = try String.fetchOne(db, sql: "SELECT title FROM notes WHERE id = ?", arguments: [noteId]) else {
            return []
        }
        
        guard let head = try head(db, title: title) else {
            return try Int.fetchAll(db, sql: "SELECT rowid FROM notes_fts WHERE id = ? ORDER BY rowid", arguments: [noteId])
        }
        
        return try Int.fetchAll(db, sql: """
            WITH RECURSIVE own(entry) AS (
              SELECT ? UNION ALL
              SELECT f.rowid FROM own JOIN notes_fts f ON f.rowid = own.entry + 1 WHERE f.id = ?
            )
            SELECT entry FROM own
            """, arguments: [head, noteId])
    }
    
    // MARK: - Private
    private func head(_ db: Database, title: String) throws -> Int? {
        // A quotation mark or a NUL would end the phrase. Neither is part of a word.
        let scalars = title.unicodeScalars.map { scalar -> Unicode.Scalar in scalar == "\"" || scalar == "\0" ? " " : scalar }
        let phrase = String(String.UnicodeScalarView(scalars))
        
        return try Int.fetchOne(
            db,
            sql: "SELECT rowid FROM notes_fts WHERE notes_fts MATCH ? AND id = ? AND section = ''",
            arguments: ["title : \"\(phrase)\"", noteId]
        )
    }
}
