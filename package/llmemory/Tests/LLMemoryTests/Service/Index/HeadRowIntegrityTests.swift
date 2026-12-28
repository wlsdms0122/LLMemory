//
//  HeadRowIntegrityTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Head Row Integrity Tests", .serialized)
struct HeadRowIntegrityTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note without its head row in the search index is reported at level 2")
    func missingHeadRowIsReported() throws {
        // Given
        home.createNote(id: "harbor")
        try home.write { database in try database.execute(sql: "DELETE FROM note_entries WHERE section = ''") }
        
        // When
        let (ok, messages) = try home.verify(level: .l2)
        
        // Then
        #expect(!ok)
        #expect(messages.contains { message in message.hasPrefix("L2\tfts-headless\tharbor") })
    }
    
    // MARK: - Public
    // MARK: - Private
}
