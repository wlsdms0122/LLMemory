//
//  CandidateDiscoveryTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("CandidateDiscovery Tests", .serialized)
struct CandidateDiscoveryTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var detector: CandidateDetector { home.candidateDetector }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("notes that share an entity form a cluster")
    func sharedEntityFormsACluster() throws {
        // Given
        seedEntityGroup(count: 4)
        
        // When
        let clusters = try home.readScope { db in
            try detector.clusters(db, minSize: 2, maxSize: 50, limit: 20)
        }
        
        // Then
        #expect(clusters.map { cluster in Set(cluster.members.map(\.id)) } == [["clc-1", "clc-2", "clc-3", "clc-4"]])
    }
    
    @Test("maxSize drops a component instead of returning a truncated one")
    func clustersDropOversizedComponents() throws {
        // Given
        seedEntityGroup(count: 4)
        
        // When
        let capped = try home.readScope { db in
            try detector.clusters(db, maxSize: 3, limit: 20)
        }
        
        // Then
        #expect(capped.isEmpty)
    }
    
    @Test("a cold pair sharing a rare token is a missing edge, and stops being one once linked")
    func missingEdgeSurfacesThenExcludesLinkedPair() throws {
        // Given
        let shared = "zalgonics qwertium flibberwock"
        
        home.createNote(id: "me-a", title: "A", tags: ["tech"], content: "## A\n\(shared) alpha\n")
        home.createNote(id: "me-b", title: "B", tags: ["tech"], content: "## B\n\(shared) beta\n")
        
        // When
        
        // Then
        #expect(try missingEdgeHoldsTheSeededPair(), "a cold pair sharing a rare token is a missing edge")
        
        // When
        try home.linkNotes("me-a", "me-b", kind: "assoc", weight: 0.4)
        
        // Then
        #expect(try !missingEdgeHoldsTheSeededPair(), "an already-linked pair is no longer missing an edge")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func seedEntityGroup(count: Int) {
        for index in 1 ... count {
            home.createNote(
                id: "clc-\(index)",
                title: "title \(index)",
                content: "## S\nbody \(index)\n",
                fields: ["entities": ["sharedEntity"]]
            )
        }
    }
    
    private func missingEdgeHoldsTheSeededPair() throws -> Bool {
        try home.readScope { db in
            let edges = try detector.missingEdges(db, limit: 20, ftsBm25: 0.0)
            
            return edges.contains { edge in Set([edge.first.id, edge.second.id]) == ["me-a", "me-b"] }
        }
    }
}
