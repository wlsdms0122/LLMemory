//
//  NeighborConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-6 Conformance Tests")
struct NeighborConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-6")
    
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
    
    @Test("finds the neighbors the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, now in
            let noteId = try #require(expectation.near)
            let limit = expectation.limit ?? 10
            
            guard expectation.refused != true else {
                #expect(throws: (any Error).self) {
                    try home.neighborFinder.neighbors(database, of: noteId, limit: limit, at: now)
                }
                return
            }
            
            let found = try home.neighborFinder.neighbors(database, of: noteId, limit: limit, at: now)
            let expected = try #require(expectation.neighbors)
            
            #expect(found.map(\.id) == expected.map(\.note))
            
            for (neighbor, expected) in zip(found, expected) {
                #expect(
                    abs(neighbor.score - expected.score) < 1e-9,
                    "\(neighbor.id): \(neighbor.score), not \(expected.score)"
                )
            }
        }
    }
    
    // MARK: - Private
}
