//
//  FetchTagsByNoteOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchTagsByNoteOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [String]
    let noteIds: [String]
    
    // MARK: - Initializer
    init(noteIds: [String]) {
        self.noteIds = noteIds
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String: [String]] {
        let placeholders = noteIds.map { _ in "?" }.joined(separator: ",")
        
        return try Row.fetchAll(
            db,
            sql: "SELECT note_id, tag FROM tags WHERE note_id IN (\(placeholders))",
            arguments: Arguments(noteIds)
        )
            .reduce(into: [:]) { tags, row in tags[row["note_id"], default: []].append(row["tag"]) }
    }
    
    // MARK: - Private
}
