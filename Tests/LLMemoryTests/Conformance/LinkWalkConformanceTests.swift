//
//  LinkWalkConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-2 Conformance Tests")
struct LinkWalkConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-2")
    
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
    
    @Test("finds the notes the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, now in
            let answer = try #require(expectation.answer)
            let found = try LinkExpander(
                plasticity: home.plasticity,
                siblingDiscount: home.retrievalTuning.siblingDiscount
            )
                .expand(
                    database,
                    from: try #require(expectation.from),
                    hops: try #require(expectation.hops),
                    limit: expectation.limit ?? 10,
                    kind: try expectation.kind.map { kind in try #require(LinkKind(rawValue: kind)) },
                    at: now
                )
            
            #expect(found.map(\.id) == answer.map(\.note))
            
            for (note, expected) in zip(found, answer) {
                #expect(
                    abs(note.activation - expected.activation) < 1e-9,
                    "\(note.id): \(note.activation), not \(expected.activation)"
                )
            }
        }
    }
    
    // MARK: - Private
}
