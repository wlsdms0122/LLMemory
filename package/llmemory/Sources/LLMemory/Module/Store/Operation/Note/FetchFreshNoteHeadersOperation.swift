//
//  FetchFreshNoteHeadersOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// The title and summary of each of `noteIds` that is not stale.
struct FetchFreshNoteHeadersOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [String]
    
    /// Keeps each IN (...) under SQLite's bind-variable ceiling.
    private static let chunkSize = 500
    
    let noteIds: [String]
    
    // MARK: - Initializer
    init(noteIds: [String]) {
        self.noteIds = noteIds
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [MetaRow] {
        try stride(from: 0, to: noteIds.count, by: Self.chunkSize)
            .map { start in Array(noteIds[start..<min(start + Self.chunkSize, noteIds.count)]) }
            .flatMap { chunk in
                let placeholders = chunk.map { _ in "?" }.joined(separator: ",")
                
                return try Row.fetchAll(
                    db,
                    sql: "SELECT id, title, summary FROM notes WHERE id IN (\(placeholders)) AND \(Policy.fresh(""))",
                    arguments: Arguments(chunk)
                )
                    .map { row in MetaRow(id: row["id"], title: row["title"], summary: row["summary"]) }
            }
    }
    
    // MARK: - Private
}
