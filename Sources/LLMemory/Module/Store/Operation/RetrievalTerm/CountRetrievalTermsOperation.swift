//
//  CountRetrievalTermsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct CountRetrievalTermsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = Never
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ db: Database) throws -> [(kind: String, status: String, count: Int)] {
        try Row.fetchAll(db, sql: """
            SELECT kind, status, COUNT(*) AS c FROM note_retrieval_terms WHERE \(Policy.present("note_id"))
            GROUP BY kind, status ORDER BY kind, status
            """)
            .map { row in (kind: row["kind"], status: row["status"], count: row["c"]) }
    }
    
    // MARK: - Private
}
