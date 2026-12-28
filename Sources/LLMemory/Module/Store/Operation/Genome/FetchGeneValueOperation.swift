//
//  FetchGeneValueOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// This brain's stored value for one gene, or nil when it has none and reads
/// as wild-type. Answered from the row rather than the process cache, so a
/// write that follows another write in the same unit of work sees what that
/// unit actually did.
struct FetchGeneValueOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = String
    let geneId: String
    
    // MARK: - Initializer
    init(geneId: String) {
        self.geneId = geneId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Double? {
        try Double.fetchOne(db, sql: "SELECT value FROM genome WHERE gene_id = ?", arguments: [geneId])
    }
    
    // MARK: - Private
}
