//
//  RetrievalRecord.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// What a retrieval leaves behind.
public struct RetrievalRecord: Sendable {
    // MARK: - Property
    public let sessionId: SessionId?
    public let activateIds: [String]
    let request: RetrievalRequest
    /// In the order of the answer.
    let notes: [RetrievedNote]
    
    // MARK: - Initializer
    init(
        sessionId: SessionId?,
        activateIds: [String] = [],
        request: RetrievalRequest,
        notes: [RetrievedNote]
    ) {
        self.sessionId = sessionId
        self.activateIds = activateIds
        self.request = request
        self.notes = notes
    }
    
    // MARK: - Public
    // MARK: - Private
}
