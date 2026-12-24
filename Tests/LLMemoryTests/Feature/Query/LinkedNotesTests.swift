//
//  LinkedNotesTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Testing
@testable import LLMemory

@Suite("LinkedNotes Tests", .serialized)
struct LinkedNotesTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        
        // The text matches `match-b` better than `match-a`. Each cites one note, and those lead one link farther.
        home.createNote(id: "far", content: "## A\nnothing here\n")
        home.createNote(id: "near-a", content: "## A\nnothing here\n")
        home.createNote(id: "near-b", content: "## A\nnothing here\n")
        home.createNote(id: "match-a", content: "## A\nzebra and a good many other words that make it say less\n")
        home.createNote(id: "match-b", content: "## A\nzebra zebra zebra\n")
        
        for (src, dst) in [("match-a", "near-a"), ("match-b", "near-b"), ("near-b", "far")] {
            try home.linkNotes(src, dst, kind: "reference")
        }
    }
    
    // MARK: - Test
    @Test("a text is related to what its matches lead to, in the order they matched")
    func relatedWalksFromTheMatchesInOrder() throws {
        // When
        let snapshot = try related()
        
        // Then
        #expect(snapshot.similar.map(\.id) == ["match-b", "match-a"])
        #expect(snapshot.linked.map(\.id) == ["near-b", "near-a"])
    }
    
    @Test("related walks as far as the brain is set to")
    func relatedWalksAsFarAsTheGeneSays() throws {
        // Given
        #expect(home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 2]).status == "ok")
        
        // When
        let snapshot = try related()
        
        // Then
        #expect(snapshot.linked.map(\.id) == ["near-b", "near-a", "far"])
    }
    
    @Test("a search adds only what its matches are linked to, however far related walks")
    func searchWalksOneLink() throws {
        // Given
        #expect(home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 2]).status == "ok")
        
        // When
        let extra = try home.readScope { db in
            try home.retrievalService.search(db, query: "zebra", expand: 5).extra
        }
        
        // Then
        #expect(extra.map(\.id) == ["near-b", "near-a"])
    }
    
    // MARK: - Private
    private func related() throws -> FramingSnapshot {
        try home.readScope { db in
            try home.retrievalService
                .related(db, text: "zebra", kind: nil, sessionId: nil, includeBodies: false)
                .result
                .snapshot
        }
    }
}
