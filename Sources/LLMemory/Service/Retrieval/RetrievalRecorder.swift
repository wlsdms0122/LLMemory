//
//  RetrievalRecorder.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Applies what a retrieval changed. Counting the use has to succeed; the learning signals and the record are
/// attempts, and the ones that failed come back by name.
struct RetrievalRecorder: Sendable {
    // MARK: - Property
    private let log: RetrievalLog
    private let learner: LinkLearner
    private let ledger: ReadingLedger
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        log = RetrievalLog(brain)
        learner = LinkLearner(brain)
        ledger = ReadingLedger(brain)
    }
    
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
        
        // Another caller may have deleted a note since the answer was read.
        let isThere = { (id: String) in try NoteIdentityExistsOperation(nid: id).execute(db) }
        let activateIds = try record.activateIds.filter(isThere)
        
        if !activateIds.isEmpty { try ActivateNotesOperation(ids: activateIds, now: now).execute(db) }
        
        attempt("record") {
            try db.savepoint { try log.append(db, record, at: now) }.get()
        }
        
        attempt("reading cost") {
            try db.savepoint {
                for note in try record.notes.filter({ note in try isThere(note.id) }) { try ledger.add(db, note.id, words: note.words ?? 0, at: now) }
            }.get()
        }
        
        attempt("learn") {
            try db.savepoint { try learner.learn(db, now: now) }.get()
        }
        
        return degraded
    }
    
    // MARK: - Private
}
