//
//  RetrievalLogTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

/// What LLMEMORY-9 says that a case has no form for.
@Suite("RetrievalLog Tests")
struct RetrievalLogTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        
        home.createNote(id: "garden.rose", tags: ["plant"], content: "A rose. See [[garden.pond]].\n")
        home.createNote(id: "garden.pond", tags: ["water"], content: "fish\n")
    }
    
    // MARK: - Test
    @Test("a search is kept with its conditions, an expression as one, and a note beside its matches as linked")
    func keepsSearch() async throws {
        // Given
        let sut = home.retrievalService
        
        // When
        _ = try await sut.search(
            query: "rose NOT tractor",
            tags: ["plant"],
            limit: 3,
            expand: 2,
            sessionId: nil,
            includeStale: true,
            excludeTags: ["metal"],
            raw: true
        )
        
        // Then
        let kept = try #require(try await sut.retrievals(from: .distantPast).first)
        
        #expect(kept.text == "rose NOT tractor")
        #expect(kept.expression == true)
        #expect(
            kept.conditions == RetrievalConditions(limit: 3, expand: 2, tags: ["plant"], excludeTags: ["metal"], includeStale: true)
        )
        #expect(kept.shown?.map(\.note) == ["garden.rose", "garden.pond"])
        #expect(kept.shown?.map(\.by) == ["matched", "linked"])
    }
    
    @Test("the other questions are kept with theirs, and a text is kept whole")
    func keepsConditionsOfOthers() async throws {
        // Given
        let sut = home.retrievalService
        let text = String(repeating: "rose ", count: 100)
        
        // When
        _ = try await sut.related(text: text, kind: .assoc, sessionId: nil, includeBodies: false)
        _ = try await sut.related(text: "rose", kind: nil, sessionId: nil, includeBodies: false)
        _ = try await sut.neighbors(id: "garden.rose", k: 4, sessionId: nil)
        
        // Then
        let kept = try await sut.retrievals(from: .distantPast)
        
        #expect(kept.map(\.text) == [text, "rose", nil])
        #expect(kept.map(\.conditions) == [.init(kind: "assoc"), .init(), .init(limit: 4)])
    }
    
    @Test("a note that is there by the vectors alone is kept as that")
    func keepsVectorNotes() async throws {
        // Given
        home.createNote(id: "garden.moss", content: "green\n")
        try home.write { database in
            try ReplaceNoteVectorsOperation(
                vectors: ["garden.rose": [1, 0], "garden.moss": [1, 0]],
                dimension: 2,
                builtAt: home.now
            )
                .execute(database)
        }
        
        // When
        let answer = try await home.retrievalService.related(text: "rose", kind: nil, sessionId: nil, includeBodies: false).snapshot
        let kept = try #require(try await home.retrievalService.retrievals(from: .distantPast).last)
        
        // Then
        #expect(answer.vectorLinked.map(\.id) == ["garden.moss"])
        #expect(kept.shown?.map(\.note) == ["garden.rose", "garden.pond", "garden.moss"])
        #expect(kept.shown?.map(\.by) == ["matched", "linked", "vector"])
    }
    
    @Test("what became past under a value set for a moment within a request is past")
    func staysPastWithinOneRequest() throws {
        // Given
        try home.recordReading(of: ["garden.rose"], at: home.now - 60 * 86_400)
        
        // When
        let result = home.apply([30, 3650].map { days in ["op": "set_gene", "gene": "record.retention_days", "value": days] })
        
        // Then
        let kept = try home.readScope { db in try RetrievalLog(home.brain).retrievals(db, from: 0, at: home.now) }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(kept.isEmpty)
    }
    
    @Test("the texts asked are read back newest first, with what it takes to ask them again")
    func readsQueriesBack() async throws {
        // Given
        let sut = home.retrievalService
        
        _ = try await sut.search(query: "rose", tags: ["plant"], limit: 3, expand: 0, sessionId: nil, includeStale: false, excludeTags: [], raw: false)
        _ = try await sut.related(text: "fish", kind: .sibling, sessionId: SessionId("s"), includeBodies: false)
        _ = try await sut.neighbors(id: "garden.rose", k: 4, sessionId: nil)
        try home.recordReading(of: ["garden.rose"], at: home.now)
        
        // When
        let queries = try home.readScope { db in try RetrievalLog(home.brain).queries(db, limit: 2, at: home.now) }
        
        // Then
        #expect(queries.map(\.text) == ["fish", "rose"])
        #expect(queries.map(\.sessionId) == [SessionId("s"), nil])
        #expect(queries.map(\.request.conditions) == [
            .init(kind: "sibling"),
            .init(limit: 3, expand: 0, tags: ["plant"], excludeTags: [], includeStale: false)
        ])
    }
    
    @Test("a time asked from is cut down to a whole second")
    func cutsDownTime() async throws {
        // Given
        let sut = home.retrievalService
        try home.recordReading(of: ["garden.rose"], at: home.now - 10)
        
        // When
        let from = try await sut.retrievals(from: Date(timeIntervalSince1970: Double(home.now) - 9.1))
        let after = try await sut.retrievals(from: Date(timeIntervalSince1970: Double(home.now) - 9))
        
        // Then
        #expect(from.map(\.at) == [home.now - 10])
        #expect(after.isEmpty)
    }
    
    @Test("a retrieval of a kind this build does not know is passed over")
    func passesOverUnknownKind() throws {
        // Given
        try home.recordSearch("rose", of: ["garden.rose"], at: home.now)
        try home.write { database in try database.execute(sql: "UPDATE retrievals SET kind = 'telepathy'") }
        
        // When
        let (kept, queries) = try home.readScope { db in
            (
                try RetrievalLog(home.brain).retrievals(db, from: 0, at: home.now),
                try RetrievalLog(home.brain).queries(db, limit: 10, at: home.now)
            )
        }
        
        // Then
        #expect(kept.isEmpty)
        #expect(queries.isEmpty)
    }
    
    @Test("a note that has gone by the time its retrieval is recorded is kept as ended, and fails nothing")
    func keepsNoteGoneMeanwhile() throws {
        // Given
        let (asked, read) = try home.readScope { db in
            (
                try home.retrievalService.search(db, query: "rose"),
                try #require(try home.notesService.get(db, ids: ["garden.rose", "garden.pond"], sessionId: nil).record)
            )
        }
        
        #expect(home.apply(["op": "delete_note", "id": "garden.rose", "reason": "gone"]).status == "ok")
        
        // When
        let degraded = try home.write { database in
            try [asked.record, read].flatMap { record in
                try RetrievalRecorder(home.brain).record(StoreTransaction(database), record, at: home.now)
            }
        }
        
        // Then
        let kept = try home.readScope { db in try RetrievalLog(home.brain).retrievals(db, from: 0, at: home.now) }
        let costs = try home.readScope { db in try home.candidateDetector.costlyCandidates(db, limit: 5) }
        
        #expect(degraded.isEmpty)
        #expect(costs.map(\.id) == ["garden.pond"])
        #expect(kept.first?.shown?.first?.note == "garden.rose")
        #expect(kept.first?.shown?.first?.ended == true)
    }
    
    // MARK: - Private
}
