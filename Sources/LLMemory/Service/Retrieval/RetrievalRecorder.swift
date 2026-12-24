//
//  RetrievalRecorder.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Applies what a retrieval changed. Counting the use has to succeed; the learning signals and the event are
/// attempts, and the ones that failed come back by name.
struct RetrievalRecorder: Sendable {
    // MARK: - Property
    let learner: LinkLearner
    let ledger: ReadingLedger
    
    // MARK: - Initializer
    // MARK: - Public
    func record(
        _ db: StoreTransaction,
        _ record: RetrievalRecord,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> [String] {
        var degraded: [String] = []
        
        func attempt(_ name: String, _ body: () throws -> Void) {
            do { try body() } catch { degraded.append("\(name): \(error)") }
        }
        
        if !record.activateIds.isEmpty {
            try ActivateNotesOperation(ids: record.activateIds, now: now).execute(db)
        }
        
        attempt("event") {
            try RecordEventOperation(
                kind: .retrieval,
                payload: record.payload.json,
                sessionId: record.sessionId?.rawValue,
                ts: now
            )
                .execute(db)
        }
        
        attempt("reading cost") {
            try db.savepoint {
                for (noteId, words) in record.givenWords { try ledger.add(db, noteId, words: words, at: now) }
            }.get()
        }
        
        attempt("learn") {
            try db.savepoint { try learner.learn(db, now: now) }.get()
        }
        
        return degraded
    }
    
    // MARK: - Private
}
