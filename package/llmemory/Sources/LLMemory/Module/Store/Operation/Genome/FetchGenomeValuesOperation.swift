//
//  FetchGenomeValuesOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Reads every row of the `genome` table into a dictionary from `gene_id` to `value`.
struct FetchGenomeValuesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String: Double] {
        try Row.fetchAll(db, sql: "SELECT gene_id, value FROM genome")
            .reduce(into: [:]) { values, row in values[row["gene_id"]] = row["value"] as Double }
    }
    
    // MARK: - Private
}
