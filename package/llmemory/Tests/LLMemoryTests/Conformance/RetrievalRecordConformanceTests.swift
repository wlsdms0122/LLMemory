//
//  RetrievalRecordConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("LLMEMORY-9 Conformance Tests")
struct RetrievalRecordConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-9")
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the record holds what the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, db, now in
            let since = try ConformanceReplay.start + #require(expectation.record)
            let found = try RetrievalLog(home.brain).retrievals(db, from: since, at: now)
            
            #expect(
                found.map { retrieval in .init(retrieval, from: ConformanceReplay.start) }
                    == (try #require(expectation.retrievals))
            )
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
