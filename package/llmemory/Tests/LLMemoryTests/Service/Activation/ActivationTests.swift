//
//  ActivationTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Activation Tests", .serialized)
struct ActivationTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("integrate drops what is past, and what it taught stays")
    func integrateDropsPastWindows() throws {
        // Given
        #expect(home.apply(["op": "set_gene", "gene": "record.retention_days", "value": 30]).status == "ok")
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        try home.recordReading(of: ["harbor", "orchard"], at: home.now - 31 * 86_400)
        try home.recordReading(of: ["harbor", "lamp"], at: home.now - 29 * 86_400)
        
        // When
        let result = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        let (notes, links) = try home.read { database in
            (
                try String.fetchAll(database, sql: "SELECT note_id FROM retrieval_notes ORDER BY note_id"),
                try FetchLinksOperation(kind: .cooccur).execute(database).map { link in [link.source, link.destination] }
            )
        }
        
        #expect(result.summary.windowsPruned == 1)
        #expect(notes == ["harbor", "lamp"])
        #expect(Set(links) == [["harbor", "orchard"], ["harbor", "lamp"]])
    }
    
    @Test("the note whose neighbors were asked for was not surfaced by that")
    func anchorIsNotSurfaced() async throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nsee [[orchard]]\n")
        home.createNote(id: "orchard")
        try home.recordSearch(of: ["harbor"], at: home.now - 60)
        
        // When
        _ = try await home.retrievalService.neighbors(id: "harbor", limit: 5, sessionId: nil)
        _ = try await home.retrievalService.neighbors(id: "orchard", limit: 0, sessionId: nil)
        
        // Then
        #expect(try await home.container.stats.overallStats().activation.surfaced == 2)
    }
    
    @Test("the stats count the windows that are not past, and what they surfaced")
    func statsCountActivation() async throws {
        // Given
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        try home.recordSearch(of: ["harbor", "orchard"], at: home.now - 30, sessionId: "one")
        try home.recordSearch(of: ["orchard"], at: home.now - 200 * 86_400)
        
        // When
        let activation = try await home.container.stats.overallStats().activation
        
        // Then
        #expect(activation.windows == 1)
        #expect(activation.labeledWindows == 1)
        #expect(activation.surfaced == 2)
    }
    
    // MARK: - Public
    // MARK: - Private
}
