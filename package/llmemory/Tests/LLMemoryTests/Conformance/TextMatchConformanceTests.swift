//
//  TextMatchConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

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
    @Test("matches the notes the case says, in its order", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, _ in
            let text = try #require(expectation.text)
            let found = try replay.search(database, text, limit: expectation.limit ?? 10)
            
            #expect(found.map(\.id) == expectation.matches)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
