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
    
    @Test("only the events from before the retention are dropped")
    func compactionDropsOnlyOldEvents() throws {
        // Given
        try home.write { database in
            for time in [99, 100] {
                try RecordEventOperation(kind: .capture, payload: "{}", ts: time).execute(database)
            }
        }
        
        // When
        let result = try home.write { database in
            try CompactOldEventsOperation(now: 150, retentionSec: 50).execute(database)
        }
        
        // Then
        let left = try home.read { database in try Int.fetchAll(database, sql: "SELECT ts FROM events") }
        
        #expect(result.compacted == 1)
        #expect(left == [100])
    }
    
    // MARK: - Private
}
