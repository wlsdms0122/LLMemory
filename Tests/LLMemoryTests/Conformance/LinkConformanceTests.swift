//
//  LinkConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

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
    @Test("weighs every pair as the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, now in
            let pair = try #require(expectation.pair)
            let expected = try #require(expectation.weight)
            let weight = try replay.weight(of: pair, database, at: now)
            
            #expect(abs(weight - expected) < 1e-9, "\(pair) at \(expectation.at): \(weight), not \(expected)")
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
