//
//  LinksTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLite
@testable import LLMemory

// Edges come in two families. A learned edge is a statistic that strengthens and decays; a fact edge
// states something the corpus asserts. They are stored the same way and must not be treated the same.
@Suite("Links Tests", .serialized)
struct LinksTests {
    // MARK: - Property
    private let home: MemoryHome
    

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a kind decides its own endpoints — self-loops drop, undirected kinds order")
    func endpointsAreDecidedByTheKind() {
        #expect(LinkKind.assoc.endpoints(src: "a", dst: "a") == nil, "a self-loop must drop")
        #expect(endpoints(of: LinkKind.assoc.endpoints(src: "b", dst: "a")) == ["a", "b"],
            "an undirected assoc canonicalizes to src < dst")
        #expect(endpoints(of: LinkKind.cooccur.endpoints(src: "b", dst: "a")) == ["a", "b"])
        #expect(endpoints(of: LinkKind.cooccur.endpoints(src: "a", dst: "b")) == ["a", "b"],
            "an already-ordered pair is left alone")
        #expect(endpoints(of: LinkKind.reference.endpoints(src: "b", dst: "a")) == ["b", "a"],
            "a directed reference keeps the direction it was given")
    }
    
    @Test("propose_link stores the canonical order, whichever way the caller wrote it")
    func proposeLinkCanonicalViaNormalize() throws {
        // Given
        try seedPair()
        
        // When
        let result = home.apply(["op": "propose_link", "src": "temp-b", "dst": "temp-a", "kind": "assoc"])
        
        // Then
        let row = try home.read { database in
            try Row.fetchOne(database, sql: "SELECT src, dst FROM note_links WHERE kind = 'assoc'")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(row?["src"] == "temp-a")
        #expect(row?["dst"] == "temp-b")
    }
    
    @Test("propose_link only proposes an association — a fact edge is not the caller's to assert")
    func proposeLinkRejectsNonAssocKind() throws {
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
        try home.write { database in
            for id in ["learn-a", "learn-b"] {
                try RecordEventOperation(
                    kind: .retrieval,
                    payload: EventPayload(command: .get, ["hit_ids": JSONValue([id])]).json,
                    ts: home.now - 3600
                )
                    .execute(database)
            }
        }
        
        // When
        _ = try await home.retrievalService.neighbors(id: "learn-a", k: 5, sessionId: nil)
        
        // Then
        let weight = try home.linkWeight("learn-a", "learn-b", kind: .cooccur) ?? 0
        
        #expect(weight > home.plasticity.neighborFloor, "two notes read together an hour ago are not linked")
    }
    
    @Test("deleting a note takes its edges with it")
    func cascadeOnNoteDelete() throws {
        // Given
        try seedPair()
        try home.linkNotes("temp-a", "temp-b", kind: "cooccur")
        
        // When
        try home.database().write { database in
            try database.execute(sql: "DELETE FROM note_identities WHERE id = 'temp-a'")
        }
        
        // Then
        let remaining = try home.read { database in
            try Int.fetchOne(
                database,
                sql: "SELECT COUNT(*) FROM note_links WHERE src = 'temp-a' OR dst = 'temp-a'"
            ) ?? 0
        }
        
        #expect(remaining == 0, "the foreign key cascade must reach note_links")
    }
    
    @Test("when every neighbour weighs the same, the cut is decided by id and not by luck")
    func expandCutIsDeterministicOnWeightTies() throws {
        // Given
        let neighbors = (1 ... 6).map { index in "exp-n\(index)" }
        
        try home.seedBareNotes(ids: ["exp-hub"] + neighbors)
        
        for neighbor in neighbors {
            let ordered = ["exp-hub", neighbor].sorted()
            
            try home.linkNotes(ordered[0], ordered[1], kind: "cooccur")
        }
        
        // When
        let expanded = try home.database().read { db in
            try LinkExpander(
                plasticity: home.plasticity,
                siblingDiscount: home.retrievalTuning.siblingDiscount
            )
                .expand(StoreTransaction(db), from: ["exp-hub"], limit: 3)
        }.map(\.id)
        
        // Then
        #expect(expanded == ["exp-n1", "exp-n2", "exp-n3"], "a tie must cut by id ascending — got \(expanded)")
    }
    
    @Test("a sibling edge ranks below a weaker learned one, yet stays an eligible candidate")
    func siblingRanksBelowLearnedAssociationButStaysEligible() throws {
        // Given — the sibling edges are stored at full weight, the learned one at 0.6.
        try home.seedBareNotes(ids: ["sib-hub", "sib-bro1", "sib-bro2", "sib-assoc"])
        try home.linkNotes("sib-bro1", "sib-hub", kind: "sibling")
        try home.linkNotes("sib-hub", "sib-bro2", kind: "sibling")
        try home.linkNotes("sib-assoc", "sib-hub", kind: "cooccur", weight: 0.6)
        
        // When
        let expanded = try home.database().read { db in
            try LinkExpander(
                plasticity: home.plasticity,
                siblingDiscount: home.retrievalTuning.siblingDiscount
            )
                .expand(StoreTransaction(db), from: ["sib-hub"], limit: 3)
        }.map(\.id)
        
        // Then
        #expect(expanded.first == "sib-assoc",
            "a 0.6 learned edge must outrank a 1.0 sibling edge — got \(expanded)")
        #expect(Set(expanded).isSuperset(of: ["sib-bro1", "sib-bro2"]),
            "the discount lowers the rank only — siblings must not drop out: \(expanded)")
    }
    
    @Test("the links among some notes are those of the kind with both ends there, however many the notes")
    func linksAmongNotesHaveBothEndsThere() throws {
        // Given — more notes than one IN (...) takes, so a link may join two chunks.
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
            links.map { link in [link.src, link.dst] }.sorted { lhs, rhs in lhs[0] < rhs[0] }
                == [[noteIds[0], noteIds[1]], [noteIds[2], noteIds[1_099]]]
        )
    }
    
    @Test("asking for present notes only is never what a query searches by")
    func presenceIsNotSearchedBy() throws {
        // Given — enough notes, in order, for the planner to weigh a walk of the primary key.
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
        #expect(plan.contains { step in step.contains("idx_note_links_src (src=?)") }, "\(plan)")
        #expect(plan.contains { step in step.contains("idx_note_links_dst (dst=?)") }, "\(plan)")
    }
    
    // MARK: - Private
    private func seedPair() throws {
        try home.seedBareNotes(ids: ["temp-a", "temp-b"])
    }
    
    private func endpoints(of pair: (src: String, dst: String)?) -> [String]? {
        pair.map { pair in [pair.0, pair.1] }
    }
}
