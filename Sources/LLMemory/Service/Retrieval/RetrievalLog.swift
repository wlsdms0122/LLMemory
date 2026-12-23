//
//  RetrievalLog.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// The queries this brain has been asked, as far back as its events are kept.
struct RetrievalLog: Sendable {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// The latest queries that can be run again, newest first.
    func queries(_ db: StoreTransaction, limit: Int) throws -> [LoggedQuery] {
        // Retrievals that log no text share the kind, so more events are read than queries are wanted.
        let events = try FetchEventsOperation(kind: .retrieval, latest: limit * 4).execute(db)
        
        return Array(events.lazy.compactMap(RetrievalEvent.init).compactMap(LoggedQuery.init).prefix(limit))
    }
    
    /// The stems of the question a session asked last before one that looks for `stems` (LLMEMORY-7). One that looked for
    /// nothing, or for the same, is passed over. `eventId` is that of the question itself when it is in the log.
    func stemsAskedBefore(
        _ db: StoreTransaction,
        stems: [String],
        sessionId: SessionId?,
        windowSec: Int,
        at now: Int,
        eventId: Int? = nil
    ) throws -> [String] {
        guard let sessionId else { return [] }
        
        // By their bytes, since strings compare equal across normalization forms and the index does not.
        let own = Set(stems.map { stem in Array(stem.utf8) })
        
        return try FetchEventsOperation(
            kind: .retrieval,
            beforeId: eventId,
            since: now - windowSec,
            sessionId: sessionId.rawValue
        )
            .execute(db)
            .reversed()
            .lazy
            .compactMap(RetrievalEvent.init)
            .map(\.stems)
            .first { asked in !asked.isEmpty && Set(asked.map { stem in Array(stem.utf8) }) != own } ?? []
    }
    
    // MARK: - Private
}
