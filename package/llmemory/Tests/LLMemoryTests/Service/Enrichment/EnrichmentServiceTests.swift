//
//  EnrichmentServiceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("EnrichmentService Tests", .serialized)
struct EnrichmentServiceTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var service: EnrichmentService { EnrichmentService(storage: home.store, brain: home.brain) }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the status counts terms, and proposals by whether they are followed")
    func statusCountsTermsAndProposals() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nzephyr quasar\n")
        for id in ["orchard", "lamp"] { home.createNote(id: id) }
        propose("harbor", "orchard")
        propose("harbor", "lamp", confidence: 0.1)
        home.apply(["op": "add_retrieval_terms", "id": "harbor", "kind": "alias", "terms": ["zephyr quasar"]])
        
        // When
        let status = try home.readScope { db in try service.status(db) }
        
        // Then
        #expect(status.associationTotal == 2)
        #expect(status.associationActive == 1)
        #expect(status.associationDormant == 1)
        #expect(status.termCounts.map(\.count) == [1])
    }
    
    @Test("each producer is told how many links it proposed")
    func statsAreByProducer() throws {
        // Given
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        propose("harbor", "orchard", provenance: "first")
        propose("harbor", "lamp", provenance: "first")
        propose("orchard", "lamp", provenance: "second")
        
        // When
        let stats = try home.readScope { db in try service.status(db) }.provenanceStats
        
        // Then
        #expect(stats.map(\.provenance) == ["first", "second"])
        #expect(stats.map(\.associationEdges) == [2, 1])
    }
    
    @Test("a flag of an unknown kind is neither raised nor resolved", arguments: ["flag", "resolve_flag"])
    func unknownKindIsRefused(operation: String) {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": operation, "id": "harbor", "kind": "unknown", "reason": "why"])
        
        // Then
        #expect(result.status == "rejected")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func propose(
        _ source: String,
        _ destination: String,
        provenance: String = "test",
        confidence: Double = 1
    ) {
        let result = home.apply([
            "op": "propose_link", "src": source, "dst": destination, "provenance": provenance, "confidence": confidence
        ])
        
        #expect(result.status == "ok", "\(result.error)")
    }
}
