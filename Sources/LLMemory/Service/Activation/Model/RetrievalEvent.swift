//
//  RetrievalEvent.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A retrieval as its event recorded it. A payload that does not parse is no retrieval.
struct RetrievalEvent {
    // MARK: - Property
    let id: Int
    let ts: Int
    let sessionId: SessionId?
    
    /// What the command logged about itself, by the names it wrote.
    let fields: [String: JSONValue]
    
    /// As written, so a command this build does not know still has a name.
    var command: String? { fields["cmd"]?.string }
    var hitIds: [String] { fields["hit_ids"]?.strings ?? [] }
    var expandIds: [String] { fields["expand_ids"]?.strings ?? [] }
    var surfacedIds: [String] { hitIds + expandIds }
    /// The stems it looked for, when it was asked with a text.
    var stems: [String] { fields["stems"]?.strings ?? [] }
    
    // MARK: - Initializer
    init?(_ row: EventRow) {
        guard let fields = try? JSONDecoder().decode([String: JSONValue?].self, from: Data(row.payload.utf8)) else {
            return nil
        }
        
        id = row.id
        ts = row.ts
        sessionId = SessionId(row.sessionId)
        self.fields = fields.compactMapValues { value in value }
    }
    
    // MARK: - Public
    // MARK: - Private
}
