//
//  FetchEventsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The events of one kind under a label at or after `since`, oldest first.
struct FetchEventsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (EventKind, Int, String)
    let kind: EventKind
    let since: Int
    let sessionId: String
    
    // MARK: - Initializer
    init(kind: EventKind, since: Int, sessionId: String) {
        self.kind = kind
        self.since = since
        self.sessionId = sessionId
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [EventRow] {
        try Row.fetchAll(db, sql: """
            SELECT id, ts, session_id, payload FROM events
            WHERE kind = ? AND ts >= ? AND session_id = ? ORDER BY id
            """, arguments: [kind.rawValue, since, sessionId])
            .map { row in
                EventRow(id: row["id"], ts: row["ts"], sessionId: row["session_id"], payload: row["payload"])
            }
    }
    
    // MARK: - Private
}
