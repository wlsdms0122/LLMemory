//
//  SectionAttributionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing
import SQLiteKit
@testable import LLMemory

@Suite("SectionAttribution Tests", .serialized)
struct SectionAttributionTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a hit names the section whose body actually matched")
    func searchAttributesBestMatchingSection() throws {
        // Given
        #expect(create("places", title: "places", body: """
            intro
            ## Orchard
            apples and pears
            ## Harbor
            zyqqar boats and ropes
            """).status == "ok")
        
        // When
        let hit = try hit(for: "zyqqar", in: "places")
        
        // Then
        #expect(hit != nil)
        #expect(hit?.section == "## Harbor")
    }
    
    @Test("a match on the title alone names no section — there is none to point at")
    func headOnlyMatchHasNilSection() throws {
        // Given
        #expect(home.createNote(
            id: "head-note", title: "wibblezork special title",
            tags: ["tech"], content: "## A\nplain body\n"
        ).status == "ok")
        
        // When
        let hit = try hit(for: "wibblezork", in: "head-note")
        
        // Then
        #expect(hit != nil)
        #expect(hit?.section == nil)
    }
    
    @Test("the similar surface carries the section too, not only search")
    func similarCarriesSection() throws {
        // Given
        #expect(create("sim-note", title: "sim", body: "## Alpha\nnothing\n## Beta\nqwombat data\n")
            .status == "ok")
        
        // When
        let hit = try home.read { database in
            try FramingBuilder(
                keywords: FrequencyKeywordExtractor(),
                entities: PatternEntityHinter(),
                tuning: home.retrievalTuning
            )
                .snapshot(StoreTransaction(database), text: "qwombat", at: home.now)
                .similar
                .first { similar in similar.id == "sim-note" }
        }
        
        // Then
        #expect(hit != nil)
        #expect(hit?.section == "## Beta")
    }
    
    // MARK: - Private
    @discardableResult
    private func create(_ id: String, title: String, body: String) -> OperationsResult {
        home.createNote(id: id, title: title, tags: ["tech"], content: body)
    }
    
    private func search(_ query: String) throws -> [SearchRow] {
        try home.read { database in try NoteSearcher(keywords: FrequencyKeywordExtractor(), tuning: home.retrievalTuning)
                .search(StoreTransaction(database), query: query) }
    }
    
    private func hit(for query: String, in noteId: String) throws -> SearchRow? {
        try search(query).first { hit in hit.id == noteId }
    }
}
