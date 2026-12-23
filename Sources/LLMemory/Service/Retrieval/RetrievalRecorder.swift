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
    let strengthenStep: Double
    let rebirthFactor: Double
    
    // MARK: - Initializer
    // MARK: - Public
    func record(_ db: StoreTransaction, _ record: RetrievalRecord) throws -> [String] {
        let now = Int(Date().timeIntervalSince1970)
        var degraded: [String] = []
        
        func attempt(_ name: String, _ body: () throws -> Void) {
            do { try body() } catch { degraded.append("\(name): \(error)") }
        }
        
        if !record.activateIds.isEmpty {
            try ActivateNotesOperation(ids: record.activateIds, now: now).execute(db)
        }
        
        if !record.strengthenPairs.isEmpty {
            attempt("strengthen") {
                try StrengthenLinksOperation(
                    pairs: record.strengthenPairs.map { pair in (pair.source, pair.destination) },
                    step: strengthenStep,
                    cap: 1.0
                )
                    .execute(db)
            }
        }
        
        if record.rebirthRanked.count >= 2 {
            attempt("rebirth") {
                try RebirthLinksOperation(
                    ranked: record.rebirthRanked.map { ranked in (ranked.id, ranked.factor) },
                    defaultFactor: rebirthFactor
                )
                    .execute(db)
            }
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
        
        return degraded
    }
    
    // MARK: - Private
}
