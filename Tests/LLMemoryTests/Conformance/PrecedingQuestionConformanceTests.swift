//
//  PrecedingQuestionConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-7 Conformance Tests")
struct PrecedingQuestionConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-7")
    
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
    
    @Test("answers in the order the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, db, now in
            let sessionId = SessionId(expectation.session)
            
            if let text = expectation.text {
                let found = try home.retrievalService
                    .search(db, query: text, limit: expectation.limit ?? 10, sessionId: sessionId, at: now)
                
                #expect(found.rows.map(\.id) == expectation.matches)
            }
            if let text = expectation.related {
                let found = try home.retrievalService
                    .related(db, text: text, kind: nil, sessionId: sessionId, includeBodies: false, at: now)
                    .result
                    .snapshot
                
                #expect(found.similar.map(\.id) == expectation.matches)
                #expect(found.linked.map(\.id) == expectation.answer?.map(\.note))
            }
            if let text = expectation.linked {
                let found = try home.retrievalService.search(
                    db,
                    query: text,
                    limit: try #require(expectation.limit),
                    expand: try #require(expectation.count),
                    sessionId: sessionId,
                    at: now
                )
                
                #expect(found.rows.map(\.id) == expectation.matches)
                #expect(found.extra.map(\.id) == expectation.answer?.map(\.note))
            }
            if let noteId = expectation.near {
                let found = try home.retrievalService
                    .neighbors(db, id: noteId, k: expectation.limit ?? 10, sessionId: sessionId)
                    .scores
                
                #expect(found.map(\.id) == expectation.neighbors?.map(\.note))
            }
        }
    }
    
    // MARK: - Private
}
