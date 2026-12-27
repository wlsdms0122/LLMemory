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
    func execute(_ db: Database) throws -> (notes: [String], siblingLinks: [(source: String, destination: String)]) {
        let notes = try String.fetchAll(db, sql: "SELECT id FROM notes")
        let links = try Row.fetchAll(
            db,
            sql: "SELECT src, dst FROM note_links WHERE kind = ? AND \(Policy.present("src", "dst"))",
            arguments: [LinkKind.sibling.rawValue]
        )
            .map { row in (source: row["src"] as String, destination: row["dst"] as String) }
        
        return (notes, links)
    }
    
    // MARK: - Private
}
