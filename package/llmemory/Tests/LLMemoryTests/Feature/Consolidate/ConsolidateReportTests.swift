//
//  ConsolidateReportTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("ConsolidateReport Tests", .serialized)
struct ConsolidateReportTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the tag report tells the tags of one note alone")
    func tagReportTellsRareTags() throws {
        // Given
        home.createNote(id: "harbor", tags: ["shared", "single"])
        home.createNote(id: "orchard", tags: ["shared"])
        
        // When
        let report = try home.read { database in try FetchTagReportOperation().execute(database) }
        
        // Then
        #expect(report.rare.map(\.tag) == ["single"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
