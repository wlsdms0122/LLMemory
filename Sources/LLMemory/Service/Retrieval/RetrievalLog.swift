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
    
    // MARK: - Private
}
