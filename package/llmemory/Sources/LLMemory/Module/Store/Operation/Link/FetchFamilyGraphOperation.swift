//
//  FetchFamilyGraphOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchFamilyGraphOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> FamilyGraph {
        FamilyGraph(
            notes: try String.fetchAll(db, sql: "SELECT id FROM notes"),
            siblings: try links(db, of: .sibling),
            references: try links(db, of: .reference)
        )
    }
    
    // MARK: - Private
    private func links(_ db: Database, of kind: LinkKind) throws -> [(source: String, destination: String)] {
        try Row.fetchAll(
            db,
            sql: "SELECT src, dst FROM note_links WHERE kind = ? AND \(Policy.present("src", "dst"))",
            arguments: [kind.rawValue]
        )
            .map { row in (source: row["src"] as String, destination: row["dst"] as String) }
    }
}
