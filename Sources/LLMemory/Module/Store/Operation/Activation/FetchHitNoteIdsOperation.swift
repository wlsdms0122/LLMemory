//
//  FetchHitNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Which of the notes have a hit at or after `since`, in the windows with this label when there is one.
struct FetchHitNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = ([String], Int, String?)
    /// Keeps each IN (...) under SQLite's bind-variable ceiling.
    private static let chunkSize = 500
    
    let noteIds: [String]
    let since: Int
    let label: String?
    
    // MARK: - Initializer
    init(noteIds: [String], since: Int, label: String? = nil) {
        self.noteIds = noteIds
        self.since = since
        self.label = label
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Set<String> {
        try stride(from: 0, to: noteIds.count, by: Self.chunkSize)
            .map { start in Array(noteIds[start..<min(start + Self.chunkSize, noteIds.count)]) }
            .reduce(into: []) { found, chunk in
                let placeholders = chunk.map { _ in "?" }.joined(separator: ",")
                
                found.formUnion(try String.fetchAll(db, sql: """
                    SELECT DISTINCT h.note_id FROM retrieval_hits h
                    JOIN activity_windows w ON w.id = h.window_id
                    WHERE h.note_id IN (\(placeholders)) AND h.surfaced_at >= ? AND w.label IS COALESCE(?, w.label)
                    """, arguments: Arguments(chunk + [since, label] as [ValueConvertible?])))
            }
    }
    
    // MARK: - Private
}
