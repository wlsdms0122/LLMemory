//
//  CheckLevelsTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("CheckLevels Tests", .serialized)
struct CheckLevelsTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a level tells what it finds and what every level below it finds", arguments: [
        (IntegrityLevel.l0, 0), (.l1, 2), (.l2, 3), (.l3, 4)
    ])
    func levelCarriesTheOnesBelow(level: IntegrityLevel, count: Int) async throws {
        // Given
        home.createNote(id: "edited", fields: ["priority": "eager"])
        home.createNote(id: "gone")
        
        try home.overwriteBody(of: "edited", with: "## A\nother words\n")
        try FileManager.default.removeItem(at: home.indexedPath(of: "gone"))
        try home.writeNoteFile(id: "unread", body: "words\n")
        try await Config.set(home.session, "eager.max_count", value: 0)
        
        // When
        let (isIntact, messages) = try home.verify(level: level)
        
        // Then
        let found = messages.map { message in message.components(separatedBy: "\t").prefix(3).joined(separator: " ") }
        let all = [
            "L1 missing-in-db unread", "L1 orphan-in-db gone", "L2 stale-content edited", "L3 eager-cap-exceeded 1/0"
        ]
        
        #expect(found == Array(all.prefix(count)))
        #expect(isIntact == (count == 0))
    }
    
    // MARK: - Public
    // MARK: - Private
}
