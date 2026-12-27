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
        try first.write { database in try SetMetaValueOperation(key: ConfigKey.prefix + "probe", value: "first").execute(database) }
        
        // Then
        let counts = try [first, second].map { home in
            try home.read { database in try CountNotesOperation().execute(database) }
        }
        
        #expect(counts == [1, 0])
        #expect(first.config.getString("probe", default: "none") == "first")
        #expect(second.config.getString("probe", default: "none") == "none")
    }
    
    // MARK: - Public
    // MARK: - Private
}
