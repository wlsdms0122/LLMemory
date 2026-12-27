//
//  RippleOperationFlaggingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("RippleOpFlagging Tests", .serialized)
struct RippleOperationFlaggingTests {
    // MARK: - Property
    private let home: MemoryHome
    private let links: LinkGraph
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        links = LinkGraph(home)
    }
    
    // MARK: - Test
    @Test("a note is flagged when an operation ends or invalidates the one it cites", arguments: [
        ###"""
        [{"op":"split_note","from_id":"harbor","into":[
            {"id":"pier","title":"t","summary":"s","tags":["t"],"sections":["## A"]},
            {"id":"quay","title":"t","summary":"s","tags":["t"],"sections":["## B"]}
        ]}]
        """###,
        ###"[{"op":"merge_notes","into_id":"orchard","from_ids":["harbor"],"merged_content":"x","summary":"s","tags":["t"]}]"###,
        ###"[{"op":"invalidate","id":"harbor","reason":"r"}]"###,
        ###"[{"op":"delete_note","id":"harbor","reason":"r","force":true}]"###
    ])
    func citingNoteIsFlagged(operations: String) throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "orchard")
        home.createNote(id: "map", content: "see [[harbor]]\n")
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try links.unresolvedStaleReferenceFlags(on: "map") == 1)
    }
    
    // MARK: - Public
    // MARK: - Private
}
