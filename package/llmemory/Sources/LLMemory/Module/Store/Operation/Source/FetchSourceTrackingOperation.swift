//
//  FetchSourceTrackingOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Every note whose sources were ever fingerprinted. A row with no
/// fingerprint is not tracked and never comes back.
struct FetchSourceTrackingOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [SourceTracking] {
        try Row.fetchAll(db, sql: """
            SELECT note_id, source_hash, source_stale, decl_hash FROM note_source
            WHERE source_hash IS NOT NULL AND \(Policy.present("note_id"))
            """)
            .map(SourceTracking.init)
    }
    
    // MARK: - Private
}
