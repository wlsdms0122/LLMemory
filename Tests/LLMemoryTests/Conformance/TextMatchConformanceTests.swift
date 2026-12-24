//
//  TextMatchConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-3 Conformance Tests")
struct TextMatchConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-3")
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the cases are there to be run")
    func casesAreFound() {
        #expect(!Self.cases.isEmpty)
    }
    
    @Test("matches the notes the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, _ in
            let text = try #require(expectation.text)
            let found = try NoteSearcher(keywords: FrequencyKeywordExtractor(), tuning: home.retrievalTuning)
                .search(database, query: text, limit: expectation.limit ?? 10)
            
            #expect(found.map(\.id) == expectation.matches)
        }
    }
    
    // MARK: - Private
}
