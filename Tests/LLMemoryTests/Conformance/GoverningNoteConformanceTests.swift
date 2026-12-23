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
            if let pair = expectation.pair {
                let weight = try LinkReader(plasticity: home.plasticity)
                    .pairs(database, touching: [pair[0]], at: now)
                    .first { weight in weight.other(than: pair[0]) == pair[1] }?
                    .weight ?? 0
                
                #expect(abs(weight - (try #require(expectation.weight))) < 1e-9)
            } else if let action = expectation.governs {
                let found = try ListNoteRowsOperation(.init(actions: [action])).execute(database)
                
                #expect(found.map(\.id) == expectation.governing)
            } else {
                let result = home.operationsEngine.apply(
                    database,
                    ["ops": try #require(expectation.take).map { name in ["op": name] }, "rationale": "case"],
                    sessionId: SessionId(expectation.session),
                    at: now
                )
                
                #expect(result.governedBy.map(\.id) == expectation.given)
            }
        }
    }
    
    // MARK: - Private
}
