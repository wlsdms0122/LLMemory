//
//  RecordGenomeEventOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct RecordGenomeEventOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = GenomeEventRecord
    let event: GenomeEventRecord
    
    // MARK: - Initializer
    init(event: GenomeEventRecord) {
        self.event = event
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO genome_events (gene_id, old_value, new_value, cause, detail, at)
            VALUES (?, ?, ?, ?, ?, ?)
            """, arguments: [event.geneId, event.oldValue, event.newValue, event.cause, event.detail, event.at])
    }
    
    // MARK: - Private
}
