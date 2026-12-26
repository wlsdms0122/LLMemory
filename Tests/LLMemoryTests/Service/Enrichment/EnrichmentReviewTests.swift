//
//  EnrichmentReviewTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing
import SQLiteKit
@testable import LLMemory

@Suite("EnrichmentReview Tests", .serialized)
struct EnrichmentReviewTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var tuning: EnrichmentTuning { EnrichmentTuning(home.config) }
    private var reviewer: DisagreementReviewer { DisagreementReviewer(floor: tuning.disagreeFloor) }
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
        #expect(status.assocTotal == 2)
        #expect(status.assocActive == 1)
        #expect(status.assocDormant == 1)
        #expect(status.termCounts.map(\.count) == [1])
    }
    
    @Test("each producer is told how many links it proposed and how many the vectors disagree with")
    func statsAreByProducer() throws {
        // Given
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        propose("harbor", "orchard", provenance: "first")
        propose("harbor", "lamp", provenance: "first")
        propose("orchard", "lamp", provenance: "second")
        try setVectors(["harbor": [1, 0], "orchard": [0, 1], "lamp": [1, 1]])
        
        // When
        let stats = try home.readScope { db in
            try reviewer.provenanceStats(FetchLinksOperation(kind: .assoc).execute(db), db)
        }
        
        // Then
        #expect(stats.map(\.provenance) == ["first", "second"])
        #expect(stats.map(\.assocEdges) == [2, 1])
        #expect(stats.map(\.disagreeEdges) == [1, 0])
    }
    
    @Test("vector coverage leaves stale notes out of both numbers")
    func coverageIsOfFreshNotes() throws {
        // Given
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        #expect(home.apply(["op": "invalidate", "id": "lamp", "reason": "old"]).status == "ok")
        try home.write { database in
            _ = try VectorIndexer(dimension: tuning.vectorDimension, plasticity: home.plasticity)
                .build(StoreTransaction(database))
        }
        
        // When
        let status = try home.readScope { db in try service.status(db) }
        
        // Then
        #expect(status.vectorCount == 2)
        #expect(status.noteCount == 2)
    }
    
    @Test("the flags of a disagreement close once the vectors agree")
    func flagsCloseWhenVectorsAgree() throws {
        // Given
        try seedDisagreement()
        
        // When
        try setVectors(["harbor": [1, 0], "orchard": [1, 0]])
        try review()
        
        // Then
        let resolved = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM note_events WHERE kind = 'flag_resolved'")
        }
        
        #expect(try flaggedIds().isEmpty)
        #expect(resolved == 2)
    }
    
    @Test("the flags of a disagreement close once its link is gone")
    func flagsCloseWithoutTheLink() throws {
        // Given
        try seedDisagreement()
        
        // When
        try home.write { database in try database.execute(sql: "DELETE FROM note_links") }
        try review()
        
        // Then
        #expect(try flaggedIds().isEmpty)
    }
    
    @Test("flags stay while there are no vectors to measure by")
    func flagsStayWithoutVectors() throws {
        // Given
        try seedDisagreement()
        
        // When
        try home.write { database in try database.execute(sql: "DELETE FROM note_vectors") }
        try review()
        
        // Then
        #expect(try flaggedIds() == ["harbor", "orchard"])
    }
    
    @Test("a disagreement is resolved by hand but not raised by hand, and is flagged again while it lasts")
    func flagIsMeasured() throws {
        // Given
        try seedDisagreement()
        
        // When
        let raised = home.apply(["op": "flag", "id": "harbor", "kind": "enrich_review", "reason": "by hand"])
        let resolved = home.apply(["op": "resolve_flag", "id": "harbor", "kind": "enrich_review", "reason": "it is right"])
        let candidates = try home.readScope { db in try home.candidateDetector.enrichReviewCandidates(db) }
        try review()
        
        // Then
        #expect(raised.status == "rejected")
        #expect(resolved.status == "ok", "\(resolved.error)")
        #expect(candidates.map(\.id) == ["orchard"])
        #expect(try flaggedIds() == ["harbor", "orchard"])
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
    
    /// Leaves two notes flagged, whose vectors disagree with the link proposed between them.
    private func seedDisagreement() throws {
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        propose("harbor", "orchard")
        try setVectors(["harbor": [1, 0], "orchard": [0, 1]])
        try review()
        
        #expect(try flaggedIds() == ["harbor", "orchard"])
    }
    
    private func setVectors(_ vectors: [String: [Float]]) throws {
        try home.write { database in
            try ReplaceNoteVectorsOperation(vectors: vectors, dimension: 2, builtAt: home.now).execute(database)
        }
    }
    
    private func review() throws {
        try home.write { database in
            let db = StoreTransaction(database)
            
            try reviewer.review(FetchLinksOperation(kind: .assoc).execute(db), db, now: home.now)
        }
    }
    
    private func flaggedIds() throws -> [String] {
        try home.read { database in
            try FetchFlaggedNoteIdsOperation(flag: DisagreementReviewer.flagKind).execute(database)
        }
    }
}
