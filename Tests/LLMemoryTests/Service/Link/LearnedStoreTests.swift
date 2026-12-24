//
//  LearnedStoreTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("Learned Store Tests")
struct LearnedStoreTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "graph", content: "## A\ngraph\n")
        home.createNote(id: "other", content: "## A\nsomething else\n")
    }
    
    // MARK: - Test
    @Test("an answer counts what was read in a window that has closed, though nothing has run since", arguments: [true, false])
    func answersWithClosedWindows(recordsUse: Bool) async throws {
        // Given
        try read(["graph", "other"], secondsAgo: 1000)
        
        // When
        let result = try await Container(storage: home.store, brain: home.brain, recordsUse: recordsUse)
            .retrieval
            .related(text: "graph", kind: nil, sessionId: nil, includeBodies: false)
        
        // Then
        #expect(result.snapshot.linked.map(\.id) == ["other"])
    }
    
    @Test("a window still open is left alone")
    func leavesOpenWindows() async throws {
        // Given
        try read(["graph", "other"], secondsAgo: 100)
        
        // When
        let result = try await home.container.retrieval
            .related(text: "graph", kind: nil, sessionId: nil, includeBodies: false)
        
        // Then
        #expect(result.snapshot.linked.isEmpty)
    }
    
    // MARK: - Private
    private func read(_ ids: [String], secondsAgo: Int) throws {
        try home.write { database in
            try RecordEventOperation(
                kind: .retrieval,
                payload: EventPayload(command: .get, ["hit_ids": JSONValue(ids)]).json,
                sessionId: nil,
                ts: Int(Date().timeIntervalSince1970) - secondsAgo
            )
                .execute(StoreTransaction(database))
        }
    }
}
