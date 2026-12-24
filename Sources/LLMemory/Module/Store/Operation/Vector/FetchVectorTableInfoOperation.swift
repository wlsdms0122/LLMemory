//
//  FetchVectorTableInfoOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchVectorTableInfoOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> VectorTableInfo {
        VectorTableInfo(
            builtAt: try metaValue(db, key: VectorMetaKey.builtAt),
            dimension: try metaValue(db, key: VectorMetaKey.dimension),
            count: try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM note_vectors") ?? 0
        )
    }
    
    // MARK: - Private
    private func metaValue(_ db: Database, key: String) throws -> Int? {
        try Int.fetchOne(db, sql: "SELECT CAST(value AS INTEGER) FROM meta WHERE key = ?", arguments: [key])
    }
}
