//
//  PolicyTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Policy Tests")
struct PolicyTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a note that is stale, eager, locked or made from a template is not proposed for a split", arguments: [
        "stale = 1", "priority = 'eager'", "locked = 1", "template = 'frame'"
    ])
    func guardedNoteIsNoSplitCandidate(guarded: String) async throws {
        // Given
        let home = try await MemoryHome()
        
        let content = (1...4)
            .map { index in "## Part \(index)\n" + String(repeating: "word ", count: 150) + "\n" }
            .joined()
        
        for id in ["harbor", "orchard"] { home.createNote(id: id, tags: ["one", "two", "three"], content: content) }
        
        // When
        try home.write { database in try database.execute(sql: "UPDATE notes SET \(guarded) WHERE id = 'harbor'") }
        
        // Then
        let candidates = try home.readScope { db in try home.candidateDetector.splitCandidates(db).map(\.id) }
        
        #expect(candidates == ["orchard"], "\(candidates)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
