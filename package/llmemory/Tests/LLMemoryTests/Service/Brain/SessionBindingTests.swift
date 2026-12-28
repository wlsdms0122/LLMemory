//
//  SessionBindingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("SessionBinding Tests", .serialized)
struct SessionBindingTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("what is written in one brain is not seen in another that is open beside it")
    func brainsAreIndependent() async throws {
        // Given
        let first = try await MemoryHome()
        let second = try await MemoryHome()
        
        // When
        first.createNote(id: "harbor")
        try await Genes.set(first.session, "eager.max_count", value: 7)
        
        // Then
        let counts = try [first, second].map { home in
            try home.read { database in try CountNotesOperation().execute(database) }
        }
        
        #expect(counts == [1, 0])
        #expect(first.genes.int("eager.max_count") == 7)
        #expect(second.genes.int("eager.max_count") == 20)
    }
    
    // MARK: - Public
    // MARK: - Private
}
