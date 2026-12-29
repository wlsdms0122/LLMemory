//
//  RetrievalTermTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Retrieval Term Tests", .serialized)
struct RetrievalTermTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a term of an unknown kind is refused")
    func refusesUnknownKind() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": "add_retrieval_terms", "id": "harbor", "kind": "bogus", "terms": ["x"]])
        
        // Then
        #expect(result.status == "rejected")
    }
    
    @Test("an empty list of terms is refused")
    func refusesEmptyList() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = add([], to: "harbor")
        
        // Then
        #expect(result.status == "rejected")
    }
    
    @Test("more terms than the cap allows are refused whole")
    func refusesMoreThanTheCap() throws {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = add((0 ..< 99).map { index in "term\(index)" }, to: "harbor")
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("too many"))
        #expect(try statuses(of: "harbor").isEmpty)
    }
    
    @Test("terms for a note that does not exist are refused")
    func refusesUnknownNote() {
        // Given
        
        // When
        let result = add(["x"], to: "nowhere")
        
        // Then
        #expect(result.status == "rejected")
    }
    
    @Test("an alias the note does not write itself finds the note once it is active")
    func synonymBecomesActive() throws {
        // Given
        home.createNote(id: "moon", content: "## A\nlunar trajectory\n")
        home.createNote(id: "star", content: "## A\norbital mechanics\n")
        
        // When
        let result = add(["orbital"], to: "moon")
        
        // Then
        #expect(result.status == "ok")
        #expect(try statuses(of: "moon") == ["orbital": "active"])
        #expect(try noteIds(indexedUnder: "orbital") == ["moon"])
    }
    
    @Test("an alias in conjoining letters finds the note after it is indexed again")
    func decomposedAliasOutlivesAnIndexing() throws {
        // Given
        home.createNote(id: "moon", content: "## A\nlunar trajectory\n")
        home.createNote(id: "star", content: "## A\n가중치\n")
        
        #expect(add(["가중치".decomposedStringWithCanonicalMapping], to: "moon").status == "ok")
        
        // When
        try home.reindexNote(id: "moon")
        
        // Then
        #expect(try noteIds(indexedUnder: "가중치") == ["moon"])
    }
    
    @Test("an alias with no word the corpus knows waits and finds nothing")
    func unknownAliasStaysPending() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nordinary words\n")
        
        // When
        let result = add(["xqzplmwvb"], to: "harbor")
        
        // Then
        #expect(result.status == "ok")
        #expect(try statuses(of: "harbor") == ["xqzplmwvb": "pending"])
        #expect(try noteIds(indexedUnder: "xqzplmwvb").isEmpty)
    }
    
    @Test("an alias too common to tell notes apart is rejected")
    func commonAliasIsRejected() throws {
        // Given
        for index in 0 ..< 10 { home.createNote(id: "note-\(index)", content: "## A\nubiquitous word \(index)\n") }
        
        // When
        let result = add(["ubiquitous"], to: "note-0")
        
        // Then
        let reason = try home.read { database in
            try String.fetchOne(database, sql: "SELECT reject_reason FROM note_retrieval_terms WHERE note_id = 'note-0'")
        }
        
        #expect(result.status == "ok")
        #expect(try statuses(of: "note-0") == ["ubiquitous": "rejected"])
        #expect(reason == "idf_common")
    }
    
    @Test("stale notes do not make an alias common")
    func staleNotesDoNotCount() throws {
        // Given
        for index in 0 ..< 9 { home.createNote(id: "live-\(index)", content: "## A\nfiller \(index)\n") }
        for index in 0 ..< 10 { home.createNote(id: "stale-\(index)", content: "## A\nlantern \(index)\n") }
        
        home.createNote(id: "harbor", content: "## A\nlantern\n")
        try home.write { database in try database.execute(sql: "UPDATE notes SET stale = 1 WHERE id GLOB 'stale-*'") }
        
        // When
        let result = add(["lantern"], to: "harbor")
        
        // Then
        #expect(result.status == "ok")
        #expect(try statuses(of: "harbor") == ["lantern": "active"])
    }
    
    @Test("proposing a rejected term again reopens it, and proposing an active one changes nothing")
    func rejectedTermIsReopened() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nplain words\n")
        add(["xylophonic gradient"], to: "harbor", provenance: "first")
        try home.write { database in
            try database.execute(sql: """
                UPDATE note_retrieval_terms SET status = 'rejected', reject_reason = 'unreachable', validated_at = 1
                """)
        }
        home.apply([
            "op": "patch_section", "id": "harbor", "section": "## A",
            "action": "append", "content": "xylophonic gradient\n"
        ])
        
        // When
        let second = add(["xylophonic gradient"], to: "harbor", provenance: "second")
        let third = add(["xylophonic gradient"], to: "harbor", provenance: "third")
        
        // Then
        let row = try home.read { database in
            try Row.fetchOne(database, sql: "SELECT status, provenance, reject_reason FROM note_retrieval_terms")
        }
        
        #expect(second.status == "ok")
        #expect(third.status == "ok")
        #expect(row?["status"] == "active")
        #expect(row?["provenance"] == "second")
        #expect((row?["reject_reason"] as String?) == nil)
    }
    
    @Test("a term is given up once it has waited longer than its window")
    func longPendingTermIsRejected() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nplain words\n")
        add(["xqzplmwvb", "zvbnkwqx"], to: "harbor")
        
        // When
        try home.write { database in
            try database.execute(
                sql: "UPDATE note_retrieval_terms SET created_at = ? WHERE term = 'xqzplmwvb'",
                arguments: [home.now - 2 * 86_400]
            )
            try TermValidator(keywords: FrequencyKeywordExtractor(), tuning: EnrichmentTuning(home.genes))
                .rejectStale(StoreTransaction(database))
        }
        
        // Then
        #expect(try statuses(of: "harbor") == ["xqzplmwvb": "rejected", "zvbnkwqx": "pending"])
    }
    
    @Test("purging a producer takes back its terms and links and leaves those of another")
    func purgeIsByProvenance() throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nflywheel lantern\n")
        home.createNote(id: "orchard")
        home.createNote(id: "lamp")
        #expect(add(["flywheel"], to: "harbor", provenance: "noisy").status == "ok")
        #expect(add(["lantern"], to: "harbor", provenance: "sound").status == "ok")
        for (destination, provenance) in [("orchard", "noisy"), ("lamp", "sound")] {
            #expect(home.apply([
                "op": "propose_link", "src": "harbor", "dst": destination, "provenance": provenance
            ]).status == "ok")
        }
        
        // When
        let result = home.apply(["op": "purge_enrichment", "provenance": "noisy"])
        
        // Then
        let links = try home.read { database in
            try String.fetchAll(database, sql: "SELECT provenance FROM note_links WHERE kind = 'assoc'")
        }
        
        #expect(result.status == "ok")
        #expect(try statuses(of: "harbor") == ["flywheel": "rejected", "lantern": "active"])
        #expect(try noteIds(indexedUnder: "flywheel").isEmpty)
        #expect(links == ["sound"])
    }
    
    @Test("a split asks where a term goes, and gives it to the note that is named")
    func splitRoutesTerms() throws {
        // Given
        home.createNote(id: "whole", content: "## A\nzephyr quasar\n## B\nother words\n")
        #expect(add(["zephyr quasar"], to: "whole", provenance: "maker").status == "ok")
        
        let split: [String: Any] = ["op": "split_note", "from_id": "whole", "into": [
            ["id": "first", "title": "A", "tags": ["flow"], "summary": "s", "sections": ["## A"]],
            ["id": "second", "title": "B", "tags": ["flow"], "summary": "s", "sections": ["## B"]]
        ]]
        let routing: [[String: Any]] = [["type": "term", "term": "zephyr quasar", "to": ["first"]]]
        
        // When
        let asked = home.apply(split)
        let routed = home.apply(split.merging(["routing": routing]) { _, new in new })
        
        // Then
        let rows = try home.read { database in
            try String.fetchAll(database, sql: "SELECT note_id || ' ' || COALESCE(provenance, 'nobody') FROM note_retrieval_terms")
        }
        
        #expect(asked.status == "conflict")
        #expect(asked.conflict?.unresolved.map(\.term) == ["zephyr quasar"])
        #expect(routed.status == "ok", "\(routed.error)")
        #expect(rows == ["first maker"])
    }
    
    // MARK: - Public
    // MARK: - Private
    @discardableResult
    private func add(_ terms: [String], to noteId: String, provenance: String = "test") -> OperationsResult {
        home.apply([
            "op": "add_retrieval_terms", "id": noteId, "kind": "alias", "terms": terms, "provenance": provenance
        ])
    }
    
    private func statuses(of noteId: String) throws -> [String: String] {
        try home.read { database in
            try Row.fetchAll(
                database,
                sql: "SELECT term, status FROM note_retrieval_terms WHERE note_id = ?",
                arguments: [noteId]
            )
                .reduce(into: [:]) { statuses, row in statuses[row["term"] as String] = row["status"] as String }
        }
    }
    
    private func noteIds(indexedUnder term: String) throws -> [String] {
        try home.read { database in
            try String.fetchAll(
                database,
                sql: "SELECT e.note_id FROM notes_fts f JOIN note_entries e ON e.id = f.rowid WHERE notes_fts MATCH ?",
                arguments: ["enrich:\(term)"]
            )
        }
    }
}
