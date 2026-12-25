//
//  MemoryHome+Retrieval.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

@testable import LLMemory

extension MemoryHome {
    // MARK: - Public
    /// Puts a reading of these notes in the record, with nothing learned from it yet.
    func recordReading(of ids: [String], at time: Int, sessionId: String? = nil) throws {
        try record(.read(.whole), ids.map { id in RetrievedNote(id, .opened, words: 1) }, at: time, sessionId: sessionId)
    }
    
    /// Puts a search that these notes matched in the record.
    func recordSearch(
        _ text: String = "words",
        of ids: [String],
        at time: Int,
        sessionId: String? = nil
    ) throws {
        try record(
            .search(text, isExpression: false, RetrievalConditions(limit: 5)),
            ids.map { id in RetrievedNote(id, .matched) },
            at: time,
            sessionId: sessionId
        )
    }
    
    // MARK: - Private
    private func record(_ request: RetrievalRequest, _ notes: [RetrievedNote], at time: Int, sessionId: String?) throws {
        let record = RetrievalRecord(sessionId: SessionId(sessionId), request: request, notes: notes)
        
        try write { database in try RetrievalLog(brain).append(StoreTransaction(database), record, at: time) }
    }
}
