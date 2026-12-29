//
//  SearchTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Search Tests", .serialized)
struct SearchTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a raw query is an expression of the index, operators and all")
    func rawQueryKeepsOperators() throws {
        // Given
        home.createNote(id: "both", content: "## A\nharbor and orchard\n")
        home.createNote(id: "one", content: "## A\nharbor alone\n")
        
        // When
        
        // Then
        #expect(try search("harbor NOT orchard", raw: true) == ["one"])
    }
    
    @Test("a raw query in conjoining letters finds the word in syllables")
    func rawQueryIsComposed() throws {
        // Given
        home.createNote(id: "weight", content: "## A\n가중치\n")
        
        // When
        
        // Then
        #expect(try search("가중치".decomposedStringWithCanonicalMapping, raw: true) == ["weight"])
    }
    
    @Test("a raw query of nothing finds nothing")
    func emptyRawQueryFindsNothing() throws {
        // Given
        home.createNote(id: "harbor")
        
        // When
        
        // Then
        #expect(try search(" ", raw: true).isEmpty)
    }
    
    @Test("a malformed raw query is refused by an error of its own")
    func malformedRawQueryIsRefused() throws {
        // Given
        home.createNote(id: "harbor")
        
        // When
        
        // Then
        #expect(throws: FTSMatchError.self) { try search("harbor \"", raw: true) }
    }
    
    @Test("a stray operator in a query that is not raw is text")
    func strayOperatorIsText() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nharbor\n")
        
        // When
        
        // Then
        #expect(try search("harbor \"") == ["harbor"])
    }
    
    @Test("the words of a query are read by the reader the search was given")
    func searchUsesTheGivenKeywordReader() throws {
        // Given
        struct FixedKeywords: KeywordExtracting {
            func keywords(in text: String, limit: Int) -> [String] { ["quokka"] }
        }
        
        home.createNote(id: "quokka-note", content: "## A\nquokka\n")
        
        // When
        
        // Then
        #expect(try search("harbor", keywords: FixedKeywords()) == ["quokka-note"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func search(
        _ query: String,
        raw: Bool = false,
        keywords: any KeywordExtracting = FrequencyKeywordExtractor()
    ) throws -> [String] {
        try home.readScope { db in
            try NoteSearcher(keywords: keywords)
                .search(db, query: query, raw: raw)
                .map(\.id)
        }
    }
}
