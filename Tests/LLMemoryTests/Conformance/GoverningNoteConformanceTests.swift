//
//  GoverningNoteConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-4 Conformance Tests")
struct GoverningNoteConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-4")
    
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
    
    @Test("gives the notes the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, now in
            if let action = expectation.governs {
                let found = try? home.notesService.list(database, .init(actions: [action]))
                
                #expect((found == nil) == (expectation.refused == true))
                #expect(found?.map(\.id) == expectation.governing)
            } else if let actions = expectation.take {
                let result = home.operationsEngine.apply(
                    database,
                    ["ops": actions.map { name in ["op": name] }, "rationale": "case"],
                    sessionId: SessionId(expectation.session),
                    at: now
                )
                
                #expect(result.governedBy.map(\.id) == expectation.given)
            } else {
                try checkLeftAlone(expectation, database, at: now)
            }
        }
    }
    
    // MARK: - Private
    /// What the other specs decide, asked where naming or giving might have moved it.
    private func checkLeftAlone(
        _ expectation: ConformanceCase.Expectation,
        _ database: StoreTransaction,
        at now: Int
    ) throws {
        if let pair = expectation.pair {
            let weight = try LinkReader(plasticity: home.plasticity)
                .pairs(database, touching: [pair[0]], at: now)
                .first { weight in weight.other(than: pair[0]) == pair[1] }?
                .weight ?? 0
            
            #expect(abs(weight - (try #require(expectation.weight))) < 1e-9)
        } else if let from = expectation.from {
            let found = try LinkExpander(
                plasticity: home.plasticity,
                siblingDiscount: home.retrievalTuning.siblingDiscount
            )
                .expand(database, from: from, hops: try #require(expectation.hops), limit: 10, at: now)
            
            #expect(found.map(\.id) == expectation.answer?.map(\.note))
        } else {
            let found = try NoteSearcher(keywords: FrequencyKeywordExtractor(), tuning: home.retrievalTuning)
                .search(database, query: try #require(expectation.text), limit: 10)
            
            #expect(found.map(\.id) == expectation.matches)
        }
    }
}
