//
//  FetchGenomeValuesOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Genome-domain operations — the DB vocabulary for the epigenome
/// (per-brain gene values) and its provenance ledger.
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
