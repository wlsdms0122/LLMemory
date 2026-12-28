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
    
    @Test("a flag raised again keeps its place with the new reason, and one resolved is gone but for the history")
    func flagGoesWhenResolved() throws {
        // Given
        home.createNote(id: "harbor")
        
        let flags = {
            try home.read { database in
                try Row.fetchAll(database, sql: "SELECT reason, created_at FROM ripple_flags").map { row in
                    "\(row["reason"] as String) \(row["created_at"] as Int)"
                }
            }
        }
        
        // When
        try home.write { database in
            try AddRippleFlagOperation(noteId: "harbor", kind: "stale_ref", reason: "first", now: 10).execute(database)
            try AddRippleFlagOperation(noteId: "harbor", kind: "stale_ref", reason: "second", now: 20).execute(database)
        }
        
        // Then
        #expect(try flags() == ["second 10"])
        
        // When
        let resolved = home.apply(["op": "resolve_flag", "id": "harbor", "kind": "stale_ref", "reason": "looked"])
        
        // Then
        let history = try home.read { database in
            try FetchNoteHistoryOperation(noteId: "harbor", limit: 10).execute(database).map(\.kind)
        }
        
        #expect(resolved.status == "ok", "\(resolved.error)")
        #expect(try flags().isEmpty)
        #expect(history.filter { kind in kind.hasPrefix("flag") }.sorted() == ["flag_resolved", "flagged"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func flagReferrers(of noteId: String) throws -> Int {
        try home.write { database in
            try FlagInboundReferrersOperation(targetId: noteId, reason: "test", now: home.now).execute(database)
        }
    }
}
