//
//  FetchEventsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The events of one kind, oldest first. Asking for the `latest` few turns the order around and cuts there.
struct FetchEventsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (EventKind, Int?, Int?, Int?, String?, Int?)
    let kind: EventKind
    let afterId: Int?
    let beforeId: Int?
    let since: Int?
    let sessionId: String?
    let latest: Int?
    
    // MARK: - Initializer
    init(
        kind: EventKind,
        afterId: Int? = nil,
        beforeId: Int? = nil,
        since: Int? = nil,
        sessionId: String? = nil,
        latest: Int? = nil
    ) {
        self.kind = kind
        self.afterId = afterId
        self.beforeId = beforeId
        self.since = since
        self.sessionId = sessionId
        self.latest = latest
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [EventRow] {
        var sql = "SELECT id, ts, session_id, payload FROM events WHERE kind = ?"
        var arguments: [ValueConvertible?] = [kind.rawValue]
        
        if let afterId {
            sql += " AND id > ?"
            arguments.append(afterId)
        }
        
        if let beforeId {
            sql += " AND id < ?"
            arguments.append(beforeId)
        }
        
        if let since {
            sql += " AND ts >= ?"
            arguments.append(since)
        }
        
        if let sessionId {
            sql += " AND session_id = ?"
            arguments.append(sessionId)
        }
        
        if let latest {
            sql += " ORDER BY ts DESC, id DESC LIMIT ?"
            arguments.append(latest)
        } else {
            sql += " ORDER BY id"
        }
        
        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments)).map { row in
            EventRow(id: row["id"], ts: row["ts"], sessionId: row["session_id"], payload: row["payload"])
        }
    }
    
    // MARK: - Private
}
