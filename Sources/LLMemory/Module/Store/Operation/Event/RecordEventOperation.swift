//
//  RecordEventOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLiteKit

struct RecordEventOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (EventKind, String, String?, Int?)
    let kind: EventKind
    let payload: String
    let sessionId: String?
    /// Absent means now.
    let ts: Int?
    
    // MARK: - Initializer
    init(kind: EventKind, payload: String, sessionId: String? = nil, ts: Int? = nil) {
        self.kind = kind
        self.payload = payload
        self.sessionId = sessionId
        self.ts = ts
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "INSERT INTO events (ts, kind, session_id, payload) VALUES (?, ?, ?, ?)",
            arguments: [ts ?? Int(Date().timeIntervalSince1970), kind.rawValue, sessionId, payload]
        )
    }
    
    // MARK: - Private
}
