//
//  FetchLinksOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLite

/// Links in key order: all of them, or those of one kind, or those that touch any of `noteIds`. One with an end whose
/// file is away is among them only when `includesAway` asks.
struct FetchLinksOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (LinkKind?, [String]?, Bool)
    
    /// Keeps each IN (...) under SQLite's bind-variable ceiling.
    private static let chunkSize = 500
    
    let kind: LinkKind?
    let noteIds: [String]?
    let includesAway: Bool
    
    // MARK: - Initializer
    init(kind: LinkKind? = nil, noteIds: [String]? = nil, includesAway: Bool = false) {
        self.kind = kind
        self.noteIds = noteIds
        self.includesAway = includesAway
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [LinkRow] {
        guard let noteIds else { return try fetch(db, where: [], arguments: []) }
        
        let unique = Array(Set(noteIds)).sorted()
        let rows = try stride(from: 0, to: unique.count, by: Self.chunkSize)
            .map { start in Array(unique[start..<min(start + Self.chunkSize, unique.count)]) }
            .flatMap { chunk in
                let placeholders = chunk.map { _ in "?" }.joined(separator: ",")
                
                return try fetch(
                    db,
                    where: ["(src IN (\(placeholders)) OR dst IN (\(placeholders)))"],
                    arguments: chunk + chunk
                )
            }
        
        guard unique.count > Self.chunkSize else { return rows }
        
        // A link between two chunks comes back from both.
        return Dictionary(rows.map { row in ([row.src, row.dst, row.kind], row) }) { first, _ in first }
            .sorted { lhs, rhs in lhs.key.lexicographicallyPrecedes(rhs.key) }
            .map(\.value)
    }
    
    // MARK: - Private
    private func fetch(_ db: Database, where conditions: [String], arguments: [String]) throws -> [LinkRow] {
        var conditions = conditions
        var arguments: [ValueConvertible?] = arguments
        
        if let kind {
            conditions.append("kind = ?")
            arguments.append(kind.rawValue)
        }
        
        if !includesAway { conditions.append(Policy.present("src", "dst")) }
        
        let filter = conditions.isEmpty ? "" : "WHERE \(conditions.joined(separator: " AND "))"
        
        return try Row.fetchAll(db, sql: """
            SELECT src, dst, kind, strength, strengthened_at, created_at, provenance FROM note_links
            \(filter)
            ORDER BY src, dst, kind
            """, arguments: Arguments(arguments)).map { row in
            LinkRow(
                src: row["src"],
                dst: row["dst"],
                kind: row["kind"],
                strength: row["strength"],
                strengthenedAt: row["strengthened_at"],
                createdAt: row["created_at"],
                provenance: row["provenance"]
            )
        }
    }
}
