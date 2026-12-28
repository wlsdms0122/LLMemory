//
//  ResetGeneOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct ResetGeneOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, Double?, Double, String, Int)
    let geneId: String
    let oldValue: Double?
    let wildType: Double
    let cause: String
    let at: Int
    
    // MARK: - Initializer
    init(
        geneId: String,
        oldValue: Double?,
        wildType: Double,
        cause: String,
        at: Int
    ) {
        self.geneId = geneId
        self.oldValue = oldValue
        self.wildType = wildType
        self.cause = cause
        self.at = at
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM genome WHERE gene_id = ?", arguments: [geneId])
        
        try RecordGenomeEventOperation(event: GenomeEventRecord(
            geneId: geneId,
            oldValue: oldValue,
            newValue: wildType,
            cause: cause,
            detail: "reset to wild-type",
            at: at
        ))
            .execute(db)
    }
    
    // MARK: - Private
}
