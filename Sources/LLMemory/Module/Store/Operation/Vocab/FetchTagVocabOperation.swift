//
//  FetchTagVocabOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchTagVocabOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: "SELECT tag FROM tags UNION SELECT canonical FROM tag_aliases ORDER BY 1")
    }
    
    // MARK: - Private
}
