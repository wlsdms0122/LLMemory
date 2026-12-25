//
//  FetchHitNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Which of the notes an answer had at or after `since`, in the windows with this label when there is one.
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
                    SELECT DISTINCT n.note_id
                    FROM retrieval_notes n
                    JOIN retrievals r ON r.id = n.retrieval_id
                    JOIN activity_windows w ON w.id = r.window_id
                    WHERE n.note_id IN (\(placeholders)) AND n.role != ? AND r.at >= ? AND w.label IS COALESCE(?, w.label)
                    """, arguments: Arguments(chunk + [RetrievalNoteRole.anchor.rawValue, since, label] as [ValueConvertible?])))
            }
    }
    
    // MARK: - Private
}
