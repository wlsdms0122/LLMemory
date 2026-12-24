//
//  FetchKnownFieldsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

/// What a note's own row holds of its front matter, by the keys a file writes.
struct FetchKnownFieldsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let noteId: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [String: JSONValue] {
        let row = try #require(
            try Row.fetchOne(
                db,
                sql: "SELECT title, summary, priority, template, seed, locked, stale FROM notes WHERE id = ?",
                arguments: [noteId]
            )
        )
        var fields: [String: JSONValue] = [:]
        
        for key in ["title", "summary", "priority", "template"] {
            fields[key] = (row[key] as String?).map { value in .string(value) }
        }
        for key in ["seed", "locked", "stale"] { fields[key] = .bool((row[key] as Int? ?? 0) != 0) }
        
        return fields
    }
    
    // MARK: - Private
}
