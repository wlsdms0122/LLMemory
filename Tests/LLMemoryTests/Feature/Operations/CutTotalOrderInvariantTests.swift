//
//  CutTotalOrderInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

// Rows go in from the last id to the first, so an answer in the order of insertion is seen as wrong.
@Suite("CutTotalOrderInvariant Tests", .serialized)
struct CutTotalOrderInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var detector: CandidateDetector { home.candidateDetector }

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("entity hits cut deterministically when every row shares a last-seen time")
    func entityHitsCutIsDeterministicOnLastSeenTies() throws {
        // Given
        let ids = (1 ... 6).map { index in "ent-n\(index)" }
        
        try home.seedBareNotes(ids: ids.reversed())
        try seedEntityIndex(ids: ids)
        
        // When
        let hits = try home.read { database in
            try FetchEntityHitsOperation(entities: ["lantern"], limitPerEntity: 3).execute(database)
        }
        
        // Then
        #expect(hits.map(\.noteId) == ["ent-n1", "ent-n2", "ent-n3"])
    }
    
    @Test("entity lookup cuts deterministically, named or not")
    func entityLookupCutIsDeterministicOnLastSeenTies() throws {
        // Given
        let ids = (1 ... 6).map { index in "lk-n\(index)" }
        
        try home.seedBareNotes(ids: ids.reversed())
        try seedEntityIndex(ids: ids)
        
        // When
        let named = try home.read { database in try LookupEntitiesOperation(name: "lantern", limit: 3).execute(database) }
        let all = try home.read { database in try LookupEntitiesOperation(name: nil, limit: 3).execute(database) }
        
        // Then
        #expect(named.map(\.noteId) == ["lk-n1", "lk-n2", "lk-n3"])
        #expect(all.map(\.noteId) == ["lk-n1", "lk-n2", "lk-n3"])
    }
    
    @Test("reconsolidate candidates cut deterministically when every flag shares a creation time")
    func flaggedCutIsDeterministicOnCreatedAtTies() throws {
        // Given
        let ids = (1 ... 6).map { index in "fl-n\(index)" }
        
        try home.seedBareNotes(ids: ids.reversed())
        try home.write { database in
            for noteId in ids.sorted(by: >) {
                try database.execute(sql: """
                    INSERT INTO ripple_flags (note_id, flag, reason, created_at, last_flagged_at)
                    VALUES (?, 'reconsolidate', 'r', ?, ?)
                    """, arguments: [noteId, home.now, home.now])
            }
        }
        
        // When
        let rows = try home.readScope { db in try detector.reconsolidateCandidates(db, limit: 3) }
        
        // Then
        #expect(rows.map(\.id) == ["fl-n1", "fl-n2", "fl-n3"])
    }
    
    @Test("split candidates cut deterministically when every note is the same size")
    func splitCandidatesCutIsDeterministicOnSizeTies() throws {
        // Given
        let ids = (1 ... 6).map { index in "sp-n\(index)" }
        
        try home.seedBareNotes(ids: ids.reversed())
        try home.write { database in try database.execute(sql: "UPDATE notes SET word_count = 500, section_count = 5") }
        for id in ids { try home.writeNoteFile(id: id, body: "## A\nx\n") }
        try seedTags(ids: ids) { _ in ["ta", "tb", "tc"] }
        
        // When
        let rows = try home.readScope { db in try detector.splitCandidates(db, limit: 3) }
        
        // Then
        #expect(rows.map(\.id) == ["sp-n1", "sp-n2", "sp-n3"])
    }
    
    @Test("tag co-occurrence cuts deterministically when every pair has the same count")
    func cooccurCutIsDeterministicOnCountTies() throws {
        // Given
        let ids = (1 ... 6).map { index in "co-n\(index)" }
        
        try home.seedBareNotes(ids: ids.reversed())
        try seedTags(ids: ids) { offset in ["hub", "x\(offset + 1)"] }
        
        // When
        let pairs = try home.read { database in try FetchTagCooccurrenceOperation(tags: ["hub"], limit: 3).execute(database) }
        
        // Then
        #expect(pairs.map { pair in "\(pair.tagA)|\(pair.tagB)" } == ["hub|x1", "hub|x2", "hub|x3"])
        #expect(pairs.allSatisfy { pair in pair.count == 1 })
    }
    
    @Test("cluster members come back ordered by id")
    func clusterMembersAreOrderedById() throws {
        // Given
        let ids = ["cl-a", "cl-b", "cl-c"]
        
        try home.seedBareNotes(ids: ids.reversed())
        try home.linkNotes("cl-a", "cl-b", kind: "cooccur")
        try home.linkNotes("cl-b", "cl-c", kind: "cooccur")
        
        // When
        let clusters = try home.readScope { db in try detector.clusters(db) }
        
        // Then
        #expect(clusters.count == 1)
        #expect(clusters.first?.members.map(\.id) == ["cl-a", "cl-b", "cl-c"])
    }
    
    // MARK: - Private
    private func seedTags(ids: [String], tags: (Int) -> [String]) throws {
        try home.write { database in
            var vocabulary = Set<String>()
            
            for (offset, noteId) in ids.enumerated().reversed() {
                for tag in tags(offset) {
                    if vocabulary.insert(tag).inserted {
                        try database.execute(
                            sql: "INSERT OR IGNORE INTO tag_vocab (tag, created_at) VALUES (?, ?)",
                            arguments: [tag, home.now]
                        )
                    }
                    
                    try database.execute(
                        sql: "INSERT INTO tags (note_id, tag) VALUES (?, ?)",
                        arguments: [noteId, tag]
                    )
                }
            }
        }
    }
    
    private func seedEntityIndex(ids: [String]) throws {
        try home.write { database in
            for noteId in ids.sorted(by: >) {
                try database.execute(sql: "INSERT INTO note_entities (note_id, entity) VALUES (?, 'lantern')", arguments: [noteId])
                try database.execute(
                    sql: "INSERT INTO note_usage (note_id, last_retrieved_at) VALUES (?, 1000)",
                    arguments: [noteId]
                )
            }
        }
    }
}
