//
//  FetchTemplateDependentNoteIdsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchTemplateDependentNoteIdsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = [String]
    let templateIds: [String]
    
    // MARK: - Initializer
    init(templateIds: [String]) {
        self.templateIds = templateIds
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        guard !templateIds.isEmpty else { return [] }
        
        let placeholders = templateIds.map { _ in "?" }.joined(separator: ",")
        
        return try String.fetchAll(
            db,
            sql: "SELECT id FROM notes WHERE template IN (\(placeholders))",
            arguments: Arguments(templateIds)
        )
    }
    
    // MARK: - Private
}
