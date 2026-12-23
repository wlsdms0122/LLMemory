//
//  RetrievalRecord.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

// The retrieval side effects, derived as data on the read path — usage
// activation, co-occurrence pairs, rebirth ranking and the retrieval event
// payload — already encoded, which is what lets the whole record cross to
// the write path. RetrievalRecorder applies it there.
public struct RetrievalRecord: Sendable {
    // MARK: - Property
    public let sessionId: SessionId?
    public let activateIds: [String]
    let payload: EventPayload
    /// How many words the answer gave of each note it opened.
    let givenWords: [String: Int]

    // MARK: - Initializer
    init(
        sessionId: SessionId?,
        activateIds: [String] = [],
        payload: EventPayload,
        givenWords: [String: Int] = [:]
    ) {
        self.sessionId = sessionId
        self.activateIds = activateIds
        self.payload = payload
        self.givenWords = givenWords
    }

    // MARK: - Public
    // MARK: - Private
}
