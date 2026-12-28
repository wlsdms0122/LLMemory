//
//  RippleTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Ripple Tests", .serialized)
struct RippleTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("only an inbound reference is flagged, not an outbound one and not a co-occurrence")
    func flagsOnlyInboundReference() throws {
        // Given
        try home.seedBareNotes(ids: ["boat", "harbor", "lamp", "orchard"])
        try home.linkNotes("orchard", "harbor", kind: "reference")
        try home.linkNotes("harbor", "lamp", kind: "reference")
        try home.linkNotes("boat", "harbor", kind: "cooccur")
        
        // When
        let count = try flagReferrers(of: "harbor")
        
        // Then
        let flagged = try home.read { database in
            try String.fetchAll(database, sql: "SELECT note_id FROM ripple_flags")
        }
        
        #expect(count == 1)
        #expect(flagged == ["orchard"])
    }
    
    @Test("a flagged note is proposed for reconsolidation, unless it is stale")
    func staleNoteIsNotProposed() throws {
        // Given
        try home.seedBareNotes(ids: ["harbor", "lamp", "orchard"])
        try home.linkNotes("lamp", "harbor", kind: "reference")
        try home.linkNotes("orchard", "harbor", kind: "reference")
        _ = try flagReferrers(of: "harbor")
        
        // When
        try home.write { database in try SetNoteStaleOperation(nid: "orchard", stale: true).execute(database) }
        
        // Then
        let candidates = try home.readScope { db in try home.candidateDetector.rippleCandidates(db, limit: 50).map(\.id) }
        
        #expect(candidates == ["lamp"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func flagReferrers(of noteId: String) throws -> Int {
        try home.write { database in
            try FlagInboundReferrersOperation(targetId: noteId, reason: "test", now: home.now).execute(database)
        }
    }
}
