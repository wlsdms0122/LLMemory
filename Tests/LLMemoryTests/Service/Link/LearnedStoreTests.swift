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
        try home.recordReading(of: ["graph", "other"], at: home.now - 1000)
        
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
        try home.recordReading(of: ["graph", "other"], at: home.now - 100)
        
        // When
        let result = try await home.container.retrieval
            .related(text: "graph", kind: nil, sessionId: nil, includeBodies: false)
        
        // Then
        #expect(result.snapshot.linked.isEmpty)
    }
    
    // MARK: - Private
}
