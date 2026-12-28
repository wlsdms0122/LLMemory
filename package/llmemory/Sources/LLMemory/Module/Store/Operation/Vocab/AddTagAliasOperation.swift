//
//  AddTagAliasOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct AddTagAliasOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String)
    let alias: String
    let canonical: String
    
    // MARK: - Initializer
    init(alias: String, canonical: String) {
        self.alias = alias
        self.canonical = canonical
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "INSERT OR REPLACE INTO tag_aliases (alias, canonical) VALUES (?, ?)",
            arguments: [alias, canonical]
        )
    }
    
    // MARK: - Private
}
