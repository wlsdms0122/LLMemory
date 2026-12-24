//
//  ReadingCostConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-8 Conformance Tests")
struct ReadingCostConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-8")
    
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
    
    @Test("every note costs what the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        let detector = CandidateDetector(brain: home.brain, keywords: FrequencyKeywordExtractor())
        
        // When & Then
        try replay.run(sut) { expectation, db, now in
            if let oversized = expectation.oversized {
                let found = try home.lintScanner
                    .scan(db, id: nil, code: "note-oversized", severity: nil, limit: nil, includeDismissed: false)
                
                #expect(found.map(\.target.subject) == oversized)
                return
            }
            
            let costs = try detector.costlyCandidates(db, limit: expectation.limit ?? 20, at: now)
            let expected = try #require(expectation.costs)
            
            #expect(costs.map(\.id) == expected.map(\.note))
            
            for (cost, expected) in zip(costs, expected) {
                #expect(abs(cost.wordsPerDay - expected.wordsPerDay) <= 1e-9, "\(cost.id)")
                #expect(abs(cost.wordsPerOpening - expected.wordsPerOpening) <= 1e-9, "\(cost.id)")
                #expect(abs(cost.share - expected.share) <= 1e-9, "\(cost.id)")
            }
        }
    }
    
    // MARK: - Private
}
