//
//  FetchGenomeEventsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct FetchGenomeEventsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String?, Int)
    let geneId: String?
    let limit: Int
    
    // MARK: - Initializer
    init(geneId: String?, limit: Int) {
        self.geneId = geneId
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [GenomeEventRecord] {
        try Row.fetchAll(
            db,
            sql: """
            SELECT gene_id, old_value, new_value, cause, detail, at FROM genome_events
            \(geneId == nil ? "" : "WHERE gene_id = ?")
            ORDER BY at DESC, id DESC
            LIMIT ?
            """,
            arguments: Arguments((geneId.map { geneId in [geneId] } ?? []) + [limit] as [any ValueConvertible])
        )
            .map(GenomeEventRecord.init)
    }
    
    // MARK: - Private
}
