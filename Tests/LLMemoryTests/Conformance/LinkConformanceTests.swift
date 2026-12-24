//
//  LinkConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-1 Conformance Tests")
struct LinkConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-1")
    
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
    
    @Test("weighs every pair as the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, now in
            let pair = try #require(expectation.pair)
            let expected = try #require(expectation.weight)
            let weight = try LinkReader(plasticity: home.plasticity)
                .pairs(database, touching: [pair[0]], at: now)
                .first { weight in weight.other(than: pair[0]) == pair[1] }?
                .weight ?? 0
            
            #expect(abs(weight - expected) < 1e-9, "\(pair) at \(expectation.at): \(weight), not \(expected)")
        }
    }
    
    // MARK: - Private
}
