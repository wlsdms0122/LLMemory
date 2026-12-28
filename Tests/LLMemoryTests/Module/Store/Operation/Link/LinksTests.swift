//
//  LinksTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// Edges come in two families. A learned edge is a statistic that strengthens and decays; a fact edge
/// states something the corpus asserts. They are stored the same way and must not be treated the same.
@Suite("Links Tests", .serialized)
struct LinksTests {
    // MARK: - Property
    private let home: MemoryHome
    
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a kind decides its own endpoints: self-loops drop, undirected kinds order")
    func endpointsAreDecidedByTheKind() {
        // Given
        
        // When
        
        // Then
        #expect(LinkKind.association.endpoints(source: "a", destination: "a") == nil, "a self-loop must drop")
        #expect(endpoints(of: LinkKind.association.endpoints(source: "b", destination: "a")) == ["a", "b"],
            "an undirected assoc canonicalizes to src < dst")
        #expect(endpoints(of: LinkKind.cooccur.endpoints(source: "b", destination: "a")) == ["a", "b"])
        #expect(endpoints(of: LinkKind.cooccur.endpoints(source: "a", destination: "b")) == ["a", "b"],
            "an already-ordered pair is left alone")
        #expect(endpoints(of: LinkKind.reference.endpoints(source: "b", destination: "a")) == ["b", "a"],
            "a directed reference keeps the direction it was given")
    }
    
    @Test("a proposal made the other way round is the same proposal")
    func reversedProposalIsTheSameLink() throws {
        // Given
        try seedPair()
        #expect(home.apply(["op": "propose_link", "src": "temp-a", "dst": "temp-b"]).status == "ok")
        
        // When
        let result = home.apply(["op": "propose_link", "src": "temp-b", "dst": "temp-a"])
        
        // Then
        let links = try home.read { database in try FetchLinksOperation(kind: .association).execute(database) }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(links.count == 1)
    }
    
    @Test("propose_link only proposes an association: a fact edge is not the caller's to assert")
    func proposeLinkRejectsOtherKind() throws {
        // Given
        try seedPair()
        
        // When
        let result = home.apply([
            "op": "propose_link", "src": "temp-a", "dst": "temp-b", "kind": "reference"
        ])
        
        // Then
        let count = try home.read { database in
            try Int.fetchOne(database, sql: """
                SELECT COUNT(*) FROM note_links
                WHERE kind = 'reference' AND src = 'temp-a' AND dst = 'temp-b'
                """) ?? 0
        }
        
        #expect(result.status != "ok", "a non-assoc kind must be rejected")
        #expect(count == 0, "a rejected op must leave no edge behind")
    }
    
    @Test("asking anything takes up the windows that have closed, so learning waits for no upkeep")
    func retrievalTakesUpClosedWindows() async throws {
        // Given
        home.createNote(id: "learn-a")
        home.createNote(id: "learn-b")
        for id in ["learn-a", "learn-b"] { try home.recordReading(of: [id], at: home.now - 3600) }
        
        // When
        _ = try await home.retrievalService.neighbors(id: "learn-a", limit: 5, sessionId: nil)
        
        // Then
        let weight = try home.linkWeight("learn-a", "learn-b", kind: .cooccur) ?? 0
        
        #expect(weight > home.plasticity.neighborFloor, "two notes read together an hour ago are not linked")
    }
    
    @Test("the links among some notes are those of the kind with both ends there, however many the notes")
    func linksAmongNotesHaveBothEndsThere() throws {
        // Given more notes than one `IN (...)` takes, so that a link's two ends can fall in different chunks.
        let noteIds = (0 ..< 1_100).map { index in "among-\(String(index + 1_000))" }
        
        try home.seedBareNotes(ids: noteIds + ["outside"])
        try home.linkNotes(noteIds[0], noteIds[1], kind: "cooccur")
        try home.linkNotes(noteIds[2], noteIds[1_099], kind: "cooccur")
        try home.linkNotes(noteIds[0], noteIds[3], kind: "assoc")
        try home.linkNotes(noteIds[0], "outside", kind: "cooccur")
        
        // When
        let links = try home.read { db in try FetchLinksAmongOperation(noteIds, kind: .cooccur).execute(db) }
        
        // Then
        #expect(
            links.map { link in [link.source, link.destination] }.sorted { lhs, rhs in lhs[0] < rhs[0] }
                == [[noteIds[0], noteIds[1]], [noteIds[2], noteIds[1_099]]]
        )
    }
    
    @Test("a link is given once, however many the notes whose links are asked for")
    func linksOfManyNotesAreGivenOnce() throws {
        // Given
        let noteIds = (0 ..< 1_100).map { index in "many-\(index + 1_000)" }
        
        try home.seedBareNotes(ids: noteIds)
        try home.linkNotes(noteIds[0], noteIds[1_099], kind: "cooccur")
        
        // When
        let links = try home.read { db in try FetchLinksOperation(noteIds: noteIds).execute(db) }
        
        // Then
        #expect(links.map { link in [link.source, link.destination] } == [[noteIds[0], noteIds[1_099]]])
    }
    
    @Test("asking for present notes only is never what a query searches by")
    func presenceIsNotSearchedBy() throws {
        // Given several notes and an `ORDER BY` on the primary key, so the planner has reason to weigh walking that key
        // instead of searching by `source` and `destination`.
        let noteIds = (0 ..< 5).map { index in "'plan-\(index)'" }.joined(separator: ",")
        
        // When
        let plan = try home.read { db in
            try Row.fetchAll(db, sql: """
                EXPLAIN QUERY PLAN SELECT * FROM note_links
                WHERE (src IN (\(noteIds)) OR dst IN (\(noteIds))) AND \(Policy.present("src", "dst"))
                ORDER BY src, dst, kind
                """)
        }.map { row -> String in row["detail"] }
        
        // Then
        #expect(plan.contains { step in step.contains("sqlite_autoindex_note_links_1 (src=?)") }, "\(plan)")
        #expect(plan.contains { step in step.contains("idx_note_links_dst (dst=?)") }, "\(plan)")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func seedPair() throws {
        try home.seedBareNotes(ids: ["temp-a", "temp-b"])
    }
    
    private func endpoints(of pair: (source: String, destination: String)?) -> [String]? {
        pair.map { pair in [pair.0, pair.1] }
    }
}
