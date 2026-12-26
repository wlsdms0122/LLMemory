//
//  ConsolidateReportTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import SQLiteKit
import Testing
import Foundation
@testable import LLMemory

@Suite("ConsolidateReport Tests", .serialized)
struct ConsolidateReportTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the tag report tells the tags of one note alone and the tags of none")
    func tagReportTellsRareAndUnusedTags() throws {
        // Given
        home.createNote(id: "harbor", tags: ["shared", "single"])
        home.createNote(id: "orchard", tags: ["shared"])
        home.createNote(id: "lamp", tags: ["abandoned"])
        home.apply(["op": "delete_note", "id": "lamp", "reason": "test"])
        
        // When
        let report = try home.read { database in try FetchTagReportOperation().execute(database) }
        
        // Then
        #expect(report.rare.map(\.tag) == ["single"])
        #expect(report.unused == ["abandoned"])
    }
    
    // MARK: - Private
}
