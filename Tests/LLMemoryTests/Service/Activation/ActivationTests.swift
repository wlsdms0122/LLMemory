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
    
    private var deriver: ActivityWindowDeriver { ActivityWindowDeriver(windowGapSec: home.activationTuning.windowGapSec) }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("an event is taken into a window once, however often windows are derived")
    func eventIsDerivedOnce() throws {
        // Given
        home.createNote(id: "harbor")
        try recordRetrieval(of: ["harbor"], at: 2_000_000)
        
        // When
        let first = try home.write { database in try deriver.derive(StoreTransaction(database)) }
        let second = try home.write { database in try deriver.derive(StoreTransaction(database)) }
        
        // Then
        let hits = try home.read { database in try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM retrieval_hits") }
        
        #expect(first.eventsConsumed == 1)
        #expect(second.eventsConsumed == 0)
        #expect(hits == 1)
    }
    
    @Test("integrate derives the trace before compacting the raw events it came from")
    func integrateDerivesBeforeCompaction() throws {
        // Given
        let old = home.now - 40 * 86_400
        
        home.createNote(id: "harbor")
        try recordRetrieval(of: ["harbor"], at: old)
        
        // When
        _ = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        let (events, hits) = try home.read { database in
            (
                try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM events WHERE ts = ?", arguments: [old]),
                try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM retrieval_hits")
            )
        }
        
        #expect(events == 0)
        #expect(hits == 1)
    }
    
    @Test("integrate drops a window with its hits once its retention has passed, and what it taught stays")
    func integrateDropsOldWindows() async throws {
        // Given
        try await Config.set(home.session, "activation.retention_days", value: 10)
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        try recordRetrieval(of: ["harbor", "orchard"], by: .get, at: home.now - 11 * 86_400)
        try recordRetrieval(of: ["harbor", "lamp"], by: .get, at: home.now - 9 * 86_400)
        
        // When
        let result = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        let (hits, links) = try home.read { database in
            (
                try String.fetchAll(database, sql: "SELECT note_id FROM retrieval_hits ORDER BY note_id"),
                try FetchLinksOperation(kind: .cooccur).execute(database).map { link in [link.src, link.dst] }
            )
        }
        
        #expect(result.summary.windowsPruned == 1)
        #expect(hits == ["harbor", "lamp"])
        #expect(Set(links) == [["harbor", "orchard"], ["harbor", "lamp"]])
    }
    
    @Test("a window that may still be claimed as used is kept, however short the retention")
    func integrateKeepsClaimableWindows() async throws {
        // Given
        try await Config.set(home.session, "activation.retention_days", value: 0)
        home.createNote(id: "harbor")
        try recordRetrieval(of: ["harbor"], at: home.now - 80_000)
        
        // When
        let result = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        #expect(result.summary.windowsPruned == 0)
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
        try recordRetrieval(of: ["quay-note"], at: home.now - 60)
        
        // When
        var operation: [String: Any] = ["op": "mark_used", "ids": ["quay-note"]]
        operation["response"] = response
        let result = home.apply(operation)
        
        // Then
        let signals = try home.read { database in
            try String.fetchAll(database, sql: "SELECT used_signal FROM retrieval_hits WHERE used_signal IS NOT NULL")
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
    
    @Test("a mark made in a session does not reach what another session was shown")
    func markStaysInItsSession() throws {
        // Given
        let marker = UsageMarker(lookbackSec: home.activationTuning.usedLookbackSec)
        
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        try recordRetrieval(of: ["harbor"], at: home.now - 120, sessionId: "one")
        try recordRetrieval(of: ["orchard"], at: home.now - 10, sessionId: "two")
        
        try home.write { database in
            let db = StoreTransaction(database)
            try deriver.derive(db)
            
            // When
            let marked = try marker.mark(db, noteIds: ["harbor"], response: nil, sessionId: SessionId("one"), now: home.now)
            
            // Then
            #expect(marked.first?.signal == "reported")
            #expect(throws: UsageError.self) {
                try marker.mark(db, noteIds: ["orchard"], response: nil, sessionId: SessionId("one"), now: home.now)
            }
        }
    }
    
    @Test("the stats count the windows, what they surfaced and what of it was used")
    func statsCountActivation() throws {
        // Given
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
        try recordRetrieval(of: ["harbor", "orchard"], at: home.now - 30, sessionId: "one")
        try home.write { database in
            let db = StoreTransaction(database)
            
            try deriver.derive(db)
            _ = try UsageMarker(lookbackSec: 60).mark(db, noteIds: ["harbor"], response: nil, sessionId: nil, now: home.now)
        }
        
        // When
        let activation = try home.read { database in try OverallStatsOperation().execute(database) }.activation
        
        // Then
        #expect(activation.windows == 1)
        #expect(activation.labeledWindows == 1)
        #expect(activation.surfaced == 2)
        #expect(activation.used == 1)
    }
    
    // MARK: - Private
    private func recordRetrieval(
        of ids: [String],
        by command: RetrievalCommand = .search,
        at time: Int,
        sessionId: String? = nil
    ) throws {
        try home.write { database in
            try RecordEventOperation(
                kind: .retrieval,
                payload: EventPayload(command: command, ["hit_ids": JSONValue(ids)]).json,
                sessionId: sessionId,
                ts: time
            )
                .execute(database)
        }
    }
}
