//
//  FetchLinksAmongOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import SQLiteKit

/// Links of one kind with both ends among `noteIds`, in no order.
struct FetchLinksAmongOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = ([String], LinkKind)
    
    /// Keeps each IN (...) under SQLite's bind-variable ceiling.
    private static let chunkSize = 500
    
    let noteIds: [String]
    let kind: LinkKind
    
    // MARK: - Initializer
    init(_ noteIds: [String], kind: LinkKind) {
        self.noteIds = noteIds
        self.kind = kind
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [LinkRow] {
        let unique = Array(Set(noteIds)).sorted()
        let chunks = stride(from: 0, to: unique.count, by: Self.chunkSize)
            .map { start in Array(unique[start..<min(start + Self.chunkSize, unique.count)]) }
        
        return try chunks.flatMap { sources in
            try chunks.flatMap { destinations in try fetch(db, from: sources, to: destinations) }
        }
    }
    
    // MARK: - Private
    private func fetch(_ db: Database, from sources: [String], to destinations: [String]) throws -> [LinkRow] {
        let placeholders = { (ids: [String]) in ids.map { _ in "?" }.joined(separator: ",") }
        
        return try Row.fetchAll(db, sql: """
            SELECT src, dst, kind, strength, strengthened_at, created_at, provenance FROM note_links
            WHERE src IN (\(placeholders(sources))) AND dst IN (\(placeholders(destinations))) AND kind = ?
            """, arguments: Arguments(sources + destinations + [kind.rawValue])).map { row in LinkRow(row) }
    }
}
