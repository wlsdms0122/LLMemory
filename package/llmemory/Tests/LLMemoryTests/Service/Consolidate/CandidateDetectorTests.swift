//
//  CandidateDetectorTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("CandidateDetector Tests", .serialized)
struct CandidateDetectorTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private var detector: CandidateDetector { home.candidateDetector }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("invalidate refuses an eager note: the boot set cannot be emptied by a candidate sweep")
    func invalidateRejectsEagerNote() {
        // Given
        let created = home.createNote(
            id: "cand-inv-eager1",
            title: "eager protected",
            content: "## A\nbody\n",
            fields: ["priority": "eager"]
        )
        
        #expect(created.status == "ok", "failed to create the eager note: \(created.error)")
        
        // When
        let result = home.apply(["op": "invalidate", "id": "cand-inv-eager1", "reason": "should be blocked"])
        
        // Then
        #expect(result.status != "ok", "invalidate was allowed on an eager note: the handler guard is missing")
    }
    
    @Test("near-duplicate detection passes over a note whose file goes while it looks")
    func nearDuplicatesPassOverAFileThatGoes() async throws {
        // Given
        for id in ["garden.rose", "garden.fern", "garden.moss"] { home.createNote(id: id, content: "## A\nwater it at dawn\n") }
        
        let file = home.layout.file(forId: "garden.fern")
        let aside = home.url.appendingPathComponent("aside.md")
        
        let mover = Task.detached {
            while !Task.isCancelled {
                guard rename(file.path, aside.path) == 0, rename(aside.path, file.path) == 0 else {
                    throw TestFailure("not moved")
                }
            }
        }
        
        // When
        let found = Result {
            try home.readScope { db in try (0..<300).map { _ in try detector.nearDuplicates(db, limit: 50).count } }
        }
        
        mover.cancel()
        try await mover.value
        
        // Then
        #expect(throws: Never.self) { try found.get() }
    }
    
    @Test("near-duplicate detection leaves a stale note off the surface")
    func nearDuplicatesExcludeStale() throws {
        // Given
        let body = "## A\nndupsharedtoken alpha beta gamma delta epsilon shared identical body\n"
        
        for id in ["ndup-a", "ndup-b", "ndup-stale"] {
            home.createNote(id: id, title: "ndupsharedtoken doc", content: body)
        }
        
        try markStale(ids: ["ndup-stale"])
        
        // When
        let duplicates = try home.readScope { db in
            try detector.nearDuplicates(db, limit: 50)
        }
        
        // Then
        let touched = Set(duplicates.flatMap { pair in [pair.first.id, pair.second.id] })
        
        #expect(!touched.contains("ndup-stale"), "a stale note surfaced as a near-duplicate candidate")
        #expect(touched.contains("ndup-a") && touched.contains("ndup-b"),
            "the active pair was not found: the baseline itself is broken")
    }
    
    @Test("two notes are near-duplicates when they share enough of all their words, though not of the smaller one's")
    func nearDuplicatesByEitherMeasure() throws {
        // Given
        let shared = "boat harbor lamp orchard river stone"
        
        home.createNote(id: "first", content: "## A\n\(shared) meadow bridge\n")
        home.createNote(id: "second", content: "## A\n\(shared) candle window\n")
        
        // When
        let duplicates = try home.readScope { db in try detector.nearDuplicates(db) }
        
        // Then
        #expect(duplicates.map { pair in [pair.first.id, pair.second.id] } == [["first", "second"]])
        #expect(duplicates.first.map { pair in pair.containment < 0.85 && pair.jaccard >= 0.6 } == true)
    }
    
    @Test("two notes whose only links lead to a stale note count as unlinked")
    func missingEdgeFtsFallbackWhenOnlyNeighborsOffSurface() throws {
        // Given
        let shared = "## A\ndeadedgetoken zephyr quasar nimbus vortex shared distinctive body\n"
        
        try create(id: "dead-a", title: "deadedgetoken doc", content: shared)
        try create(id: "dead-b", content: "## A\nplain unrelated filler\n")
        try create(id: "dead-c", tag: "tech", title: "deadedgetoken doc", content: shared)
        for id in ["dead-a", "dead-c"] { try home.linkNotes(id, "dead-b", kind: "cooccur") }
        
        let invalidated = home.apply(["op": "invalidate", "id": "dead-b", "reason": "test"])
        
        #expect(invalidated.status == "ok", "invalidate failed: \(invalidated.error)")
        
        // When
        let edges = try home.readScope { db in
            try detector.missingEdges(db, limit: 20, perNote: 3, ftsBm25: 0)
        }
        
        // Then
        let pairs = Set(edges.map { edge in "\(edge.first.id)|\(edge.second.id)" })
        #expect(pairs.contains("dead-a|dead-c"),
            "a link to a stale note counted")
    }
    
    @Test("a note in conjoining letters is near one that has its words in syllables")
    func decomposedNoteIsNear() throws {
        // Given
        let text = "## A\n가중치가 저장소에서 기억으로 옮겨지는 순서와 까닭을 적는다\n"
        
        try create(id: "syllables", title: "가중치", content: text)
        try create(id: "letters", title: "저장소", content: text.decomposedStringWithCanonicalMapping)
        try create(id: "filler", content: "## A\nplain unrelated filler\n")
        // A linked note looks for no neighbor, so the one in letters has to find the other.
        try home.linkNotes("syllables", "filler", kind: "cooccur")
        
        // When
        let found = try home.readScope { db in
            (
                near: try detector.nearDuplicates(db, limit: 10).count,
                edges: try detector.missingEdges(db, limit: 20, perNote: 3, ftsBm25: 0)
                    .map { edge in "\(edge.first.id)|\(edge.second.id)" }
            )
        }
        
        // Then
        #expect(found.near == 1)
        #expect(found.edges.contains("letters|syllables"))
    }
    
    @Test("notes that name one entity are one cluster, and one that names it but is stale is not in it")
    func clustersJoinNotesOfOneEntity() throws {
        // Given
        for id in ["boat", "harbor", "lamp", "orchard"] {
            #expect(home.createNote(id: id, tags: [id], content: "## A\n\(id)\n", fields: ["entities": ["Lighthouse"]]).status == "ok")
        }
        
        try markStale(ids: ["harbor"])
        
        // When
        let clusters = try home.readScope { db in try detector.clusters(db) }
        
        // Then
        #expect(clusters.map { cluster in cluster.members.map(\.id) } == [["boat", "lamp", "orchard"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func create(id: String, tag: String = "flow", title: String = "title", content: String) throws {
        let result = home.createNote(id: id, title: title, tags: [tag], content: content)
        
        guard result.status == "ok" else { throw TestFailure("failed to create \(id): \(result.error)") }
    }
    
    private func markStale(ids: [String]) throws {
        try home.database().write { database in
            for id in ids {
                try database.execute(
                    sql: "UPDATE notes SET stale = 1 WHERE id = ?",
                    arguments: [id]
                )
            }
        }
    }
}
