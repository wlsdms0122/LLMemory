//
//  SetGeneOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct SetGeneOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, Double, Double?, String, String?, Int)
    let geneId: String
    let value: Double
    let oldValue: Double?
    let cause: String
    let detail: String?
    let ts: Int

    // MARK: - Initializer
    init(
        geneId: String,
        value: Double,
        oldValue: Double?,
        cause: String,
        detail: String?,
        ts: Int
    ) {
        self.geneId = geneId
        self.value = value
        self.oldValue = oldValue
        self.cause = cause
        self.detail = detail
        self.ts = ts
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO genome (gene_id, value) VALUES (?, ?)
            ON CONFLICT(gene_id) DO UPDATE SET value = excluded.value
            """, arguments: [geneId, value])

        try RecordGenomeEventOperation(event: GenomeEventRecord(
            geneId: geneId,
            oldValue: oldValue,
            newValue: value,
            cause: cause,
            detail: detail,
            ts: ts
        ))
            .execute(db)
    }

    // MARK: - Private
}
