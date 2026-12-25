//
//  ActivationTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLiteKit
@testable import LLMemory

@Suite("Activation Tests", .serialized)
struct ActivationTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("integrate drops what is past, and what it taught stays")
    func integrateDropsPastWindows() throws {
        // Given
        #expect(home.apply(["op": "set_gene", "gene": "record.retention_days", "value": 30]).status == "ok")
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        try home.recordReading(of: ["harbor", "orchard"], at: home.now - 31 * 86_400)
        try home.recordReading(of: ["harbor", "lamp"], at: home.now - 29 * 86_400)
        
        // When
        let result = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        let (notes, links) = try home.read { database in
            (
                try String.fetchAll(database, sql: "SELECT note_id FROM retrieval_notes ORDER BY note_id"),
                try FetchLinksOperation(kind: .cooccur).execute(database).map { link in [link.src, link.dst] }
            )
        }
        
        #expect(result.summary.windowsPruned == 1)
        #expect(notes == ["harbor", "lamp"])
        #expect(Set(links) == [["harbor", "orchard"], ["harbor", "lamp"]])
    }
    
    @Test("a note is marked used on the caller's word, or when the response names it or repeats its words", arguments: [
        (nil, "reported"),
        ("as quay-note says", "content_overlap"),
        ("the boats came into the harbor", "content_overlap"),
        ("nothing alike", nil)
    ] as [(String?, String?)])
    func marksUse(response: String?, signal: String?) throws {
        // Given
        home.createNote(id: "quay-note", title: "Harbor", summary: "boats")
        try home.recordSearch(of: ["quay-note"], at: home.now - 60)
        
        // When
        var operation: [String: Any] = ["op": "mark_used", "ids": ["quay-note"]]
        operation["response"] = response
        let result = home.apply(operation)
        
        // Then
        let signals = try home.read { database in
            try String.fetchAll(database, sql: "SELECT used_signal FROM retrieval_notes WHERE used_signal IS NOT NULL")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(signals == [signal].compactMap { signal in signal })
    }
    
    @Test("mark_used rejects a note never surfaced in the lookback")
    func markUsedRejectsUnobserved() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": "mark_used", "ids": ["harbor"]])
        
        // Then
        #expect(result.status != "ok")
        #expect(result.error.contains("not surfaced"), "\(result.error)")
    }
    
    @Test("the note whose neighbors were asked for was not surfaced by that")
    func anchorIsNotSurfaced() async throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nsee [[orchard]]\n")
        home.createNote(id: "orchard")
        try home.recordSearch(of: ["harbor"], at: home.now - 60)
        
        // When
        _ = try await home.retrievalService.neighbors(id: "harbor", k: 5, sessionId: nil)
        _ = try await home.retrievalService.neighbors(id: "orchard", k: 0, sessionId: nil)
        
        // Then
        let result = home.apply(["op": "mark_used", "ids": ["harbor"]])
        let marked = try home.read { database in
            try String.fetchAll(database, sql: "SELECT role FROM retrieval_notes WHERE used_signal IS NOT NULL")
        }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(marked == ["matched"])
        #expect(try await home.container.stats.overallStats().activation.surfaced == 2)
    }
    
    @Test("mark_used rejects a note that was only asked about")
    func markUsedRejectsAnchor() async throws {
        // Given
        home.createNote(id: "harbor")
        _ = try await home.retrievalService.neighbors(id: "harbor", k: 5, sessionId: nil)
        
        // When
        let result = home.apply(["op": "mark_used", "ids": ["harbor"]])
        
        // Then
        #expect(result.error.contains("not surfaced"), "\(result.error)")
    }
    
    @Test("a mark made in a session does not reach what another session was shown")
    func markStaysInItsSession() throws {
        // Given
        let marker = UsageMarker(lookbackSec: home.activationTuning.usedLookbackSec)
        
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        try home.recordSearch(of: ["harbor"], at: home.now - 120, sessionId: "one")
        try home.recordSearch(of: ["orchard"], at: home.now - 10, sessionId: "two")
        
        try home.write { database in
            let db = StoreTransaction(database)
            
            // When
            let marked = try marker.mark(db, noteIds: ["harbor"], response: nil, sessionId: SessionId("one"), now: home.now)
            
            // Then
            #expect(marked.first?.signal == "reported")
            #expect(throws: UsageError.self) {
                try marker.mark(db, noteIds: ["orchard"], response: nil, sessionId: SessionId("one"), now: home.now)
            }
        }
    }
    
    @Test("the stats count the windows that are not past, what they surfaced and what of it was used")
    func statsCountActivation() async throws {
        // Given
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        try home.recordSearch(of: ["harbor", "orchard"], at: home.now - 30, sessionId: "one")
        try home.recordSearch(of: ["orchard"], at: home.now - 200 * 86_400)
        try home.write { database in
            _ = try UsageMarker(lookbackSec: 60)
                .mark(StoreTransaction(database), noteIds: ["harbor"], response: nil, sessionId: nil, now: home.now)
        }
        
        // When
        let activation = try await home.container.stats.overallStats().activation
        
        // Then
        #expect(activation.windows == 1)
        #expect(activation.labeledWindows == 1)
        #expect(activation.surfaced == 2)
        #expect(activation.used == 1)
    }
    
    // MARK: - Private
}
