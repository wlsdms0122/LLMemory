//
//  NoteTimeConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/26/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("LLMEMORY-10 Conformance Tests")
struct NoteTimeConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-10")
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note was made and last changed when the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, db, now in
            if let id = expectation.dated {
                let note = try #require(try FetchNoteCatalogOperation(ids: [id]).execute(db)[id])
                
                if let created = expectation.created { #expect(note.createdAt - ConformanceReplay.start == created) }
                #expect(note.editedAt - ConformanceReplay.start == (try #require(expectation.edited)))
            }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
