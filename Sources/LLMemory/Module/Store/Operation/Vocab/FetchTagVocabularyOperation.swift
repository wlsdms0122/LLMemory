//
//  FetchTagVocabularyOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchTagVocabularyOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> TagVocabulary {
        let aliases = try Row.fetchAll(db, sql: "SELECT alias, canonical FROM tag_aliases")
            .reduce(into: [String: String]()) { aliases, row in aliases[row["alias"]] = row["canonical"] }
        
        return TagVocabulary(
            tags: Set(try String.fetchAll(db, sql: "SELECT tag FROM tag_vocab")),
            aliases: aliases
        )
    }
    
    // MARK: - Private
}
