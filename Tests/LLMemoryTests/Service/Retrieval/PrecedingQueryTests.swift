//
//  PrecedingQueryTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing
@testable import LLMemory

/// What LLMEMORY-7 says that a case has no form for.
@Suite("PrecedingQuery Tests")
struct PrecedingQueryTests {
    // MARK: - Property
    private let home: MemoryHome
    private let session = SessionId("s")
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        
        // `alone` comes first for "default" by its id, and `linked` when "walk" was asked before.
        home.createNote(id: "alone", content: "## A\ndefault size\n")
        home.createNote(id: "linked", content: "## A\ndefault walk\n")
        for index in 0..<6 { home.createNote(id: "other-\(index)", content: "## A\nnothing of it\n") }
    }
    
    // MARK: - Test
    @Test("an expression of the index is answered by itself, whatever was asked before it")
    func expressionIsNotPrimed() async throws {
        // Given
        let sut = home.retrievalService
        try await search(sut, "walk")
        
        // When
        let ids = try await search(sut, "default", raw: true)
        
        // Then
        #expect(ids == ["alone", "linked"])
    }
    
    @Test("an expression of the index is before no query")
    func expressionPrimesNothing() async throws {
        // Given
        let sut = home.retrievalService
        try await search(sut, "walk", raw: true)
        
        // When
        let ids = try await search(sut, "default")
        
        // Then
        #expect(ids == ["alone", "linked"])
    }
    
    @Test("asking for the neighbors of a note is before no query, and the one before it still counts")
    func neighborsPrimeNothing() async throws {
        // Given
        let sut = home.retrievalService
        try await search(sut, "walk")
        _ = try await sut.neighbors(id: "alone", k: 5, sessionId: session)
        
        // When
        let ids = try await search(sut, "default")
        
        // Then
        #expect(ids == ["linked", "alone"])
    }
    
    @Test("a query that leaves no trace is before no query, and is itself answered after the one before it")
    func unrecordedQueryPrimesNothing() async throws {
        // Given
        let sut = home.retrievalService
        let unrecorded = RetrievalService(
            storage: home.store,
            brain: home.brain,
            keywords: FrequencyKeywordExtractor(),
            entities: PatternEntityHinter(),
            recordsUse: false
        )
        try await search(sut, "walk")
        try await search(unrecorded, "size")
        
        // When
        let recordedIds = try await search(sut, "default")
        let unrecordedIds = try await search(unrecorded, "default")
        
        // Then
        #expect(recordedIds == ["linked", "alone"])
        #expect(unrecordedIds == ["linked", "alone"])
    }
    
    @Test("a replay gives a logged query the one before it then, and not what was asked since")
    func replayAsksAsItWasAsked() async throws {
        // Given
        let sut = home.genomeService
        let start = home.now - 86_400
        
        try home.write { database in
            let db = StoreTransaction(database)
            
            for (offset, text) in ["walk", "default", "size"].enumerated() {
                let asked = try home.retrievalService.search(db, query: text, sessionId: session, at: start + offset)
                
                _ = try RetrievalRecorder(home.brain).record(db, asked.record, at: start + offset)
            }
        }
        
        // When
        let result = try await sut.shadow(gene: "priming.weight", value: 0, limit: 10, sampleDiffs: 5)
        
        // Then
        #expect(result.queriesReplayed == 3)
        #expect(result.diffs.map(\.query) == ["search: default"])
        #expect(result.diffs.first?.baseline == ["linked", "alone"])
        #expect(result.diffs.first?.candidate == ["alone", "linked"])
    }
    
    @Test("a replay asks an expression as one, with nothing before it")
    func replayAsksExpressionAsOne() async throws {
        // Given
        let sut = home.genomeService
        try await search(home.retrievalService, "walk")
        try await search(home.retrievalService, "default", raw: true)
        
        // When
        let result = try await sut.shadow(gene: "priming.weight", value: 0, limit: 10, sampleDiffs: 5)
        
        // Then
        #expect(result.queriesReplayed == 2)
        #expect(result.queriesChanged == 0)
    }
    
    // MARK: - Private
    @discardableResult
    private func search(_ service: any RetrievalServiceable, _ query: String, raw: Bool = false) async throws -> [String] {
        try await service.search(
            query: query,
            tags: [],
            limit: 5,
            expand: 0,
            sessionId: session,
            includeStale: false,
            excludeTags: [],
            raw: raw
        )
            .rows
            .map(\.id)
    }
}
