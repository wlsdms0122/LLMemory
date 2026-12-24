//
//  NoRecordTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("NoRecord Tests", .serialized)
struct NoRecordTests {
    // MARK: - Property
    private static let queries = [
        ["query", "search", "shared", "--session-id", "s"],
        ["query", "related", "--input", #"{"text":"shared"}"#, "--session-id", "s"],
        ["query", "neighbors", "--id", "nr-a", "--session-id", "s"],
        ["query", "get", "nr-a", "nr-b", "--session-id", "s"],
        ["query", "get", "nr-a", "--toc", "--session-id", "s"],
        ["query", "get", "nr-a", "--section", "## A", "--session-id", "s"],
        ["query", "get", "nr-a", "--budget", "5", "--session-id", "s"],
        ["query", "template", "nr-a", "--session-id", "s"]
    ]
    
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(seeded: false)
        brain.applyOps("""
            {"ops":[
              {"op":"create_note","id":"nr-a","title":"A","summary":"summary",\
            "tags":["harbor"],"content":"## A\\nshared words\\n"},
              {"op":"create_note","id":"nr-b","title":"B","summary":"summary",\
            "tags":["harbor"],"content":"## A\\nshared words\\n"}
            ],"rationale":"test"}
            """)
    }
    
    // MARK: - Test
    @Test("a query asked not to be recorded answers the same and writes nothing", arguments: queries)
    func leavesNoTrace(query: [String]) throws {
        // Given
        let before = try trace()
        
        // When
        let unrecorded = brain.run(query + ["--no-record", "--json"])
        let after = try trace()
        let recorded = brain.run(query + ["--json"])
        
        // Then
        #expect(unrecorded.succeeded, "\(unrecorded.standardError)")
        #expect(after == before)
        #expect(unrecorded.json() as? NSObject == recorded.json() as? NSObject)
        #expect(try trace() != before, "the same query leaves a trace when it is recorded")
    }
    
    // MARK: - Private
    /// Every row a query can write.
    private func trace() throws -> [String] {
        try brain.rows("SELECT id || payload FROM events ORDER BY id")
            + brain.rows("SELECT note_id || ' ' || hit_count || ' ' || last_retrieved_at FROM note_usage ORDER BY note_id")
            + brain.rows("SELECT entity || note_id || hit_count FROM entity_index ORDER BY entity, note_id")
            + brain.rows("SELECT src || dst || kind || COALESCE(strength, '') FROM note_links ORDER BY src, dst, kind")
            + brain.rows("SELECT id || note_id FROM retrieval_hits ORDER BY id")
            + brain.rows("SELECT key || value FROM meta ORDER BY key")
    }
}
