//
//  LinkConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLite
import Testing
@testable import LLMemory

@Suite("LLMEMORY-1 Conformance Tests")
struct LinkConformanceTests {
    // MARK: - Property
    private static let start = 1_700_000_000
    
    private static let cases: [ConformanceCase] = {
        let folder = PackageSource().file("spec/LLMEMORY-1/cases")
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        
        return files
            .filter { file in file.pathExtension == "json" }
            .sorted { lhs, rhs in lhs.path < rhs.path }
            .map { file in try! JSONDecoder().decode(ConformanceCase.self, from: Data(contentsOf: file)) }
    }()
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the cases are there to be run")
    func casesAreFound() {
        #expect(!Self.cases.isEmpty)
    }
    
    @Test("weighs every pair as the case says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        for (gene, value) in sut.parameters ?? [:] {
            #expect(home.apply(["op": "set_gene", "gene": gene, "value": value]).status == "ok")
        }
        for id in sut.noteIds.sorted() {
            home.createNote(
                id: id,
                content: "## A\nfirst part of \(id)\n## B\nsecond part of \(id)\n## C\nrest of \(id)\n",
                fields: id == "eager" ? ["priority": "eager"] : [:]
            )
        }
        try home.write { database in try database.execute(sql: "DELETE FROM events") }
        
        var events = sut.events[...]
        
        for expectation in sut.expect {
            // When
            while let event = events.first, event.at <= expectation.at {
                try home.write { database in try perform(event, StoreTransaction(database)) }
                events.removeFirst()
            }
            
            // Then
            let weight = try home.write { database in
                try weigh(expectation.pair, StoreTransaction(database), at: Self.start + expectation.at)
            }
            
            #expect(
                abs(weight - expectation.weight) < 1e-9,
                "\(expectation.pair) at \(expectation.at): \(weight), not \(expectation.weight)"
            )
        }
    }
    
    // MARK: - Private
    private func perform(_ event: ConformanceCase.Event, _ db: StoreTransaction) throws {
        let now = Self.start + event.at
        let context = HandlerContext(sessionId: nil, now: now, brain: home.brain)
        let writer = LinkWriter(plasticity: home.plasticity)
        
        if let ids = event.read { try record(.get, ids, event, db, at: now) }
        if let ids = event.show { try record(.search, ids, event, db, at: now) }
        if event.upkeep == true { try takeUp(db, at: now) }
        if let pair = event.propose {
            _ = try writer.propose(
                db,
                src: pair[0],
                dst: pair[1],
                confidence: event.confidence ?? 1,
                provenance: event.provenance,
                at: now
            )
        }
        if let provenance = event.withdraw {
            _ = try PurgeEnrichmentProvenanceOperation(provenance: provenance, now: now).execute(db)
        }
        if let pair = event.assert {
            try InsertLineageLinkOperation(
                src: pair[0],
                dst: pair[1],
                kind: try #require(LinkKind(rawValue: event.kind ?? "")),
                now: now
            )
                .execute(db)
        }
        if let id = event.merge {
            try takeUp(db, at: now)
            _ = try MergeNotesHandler().write(
                [
                    "into_id": event.into?.ids.first ?? "",
                    "from_ids": [id],
                    "merged_content": "## A\nmerged\n",
                    "summary": "merged",
                    "tags": ["tech"]
                ],
                context,
                db
            )
        }
        if let id = event.split {
            try takeUp(db, at: now)
            let sections = event.keep == true ? [["## A"]] : [["## A"], ["## B", "## C"]]
            _ = try SplitNoteHandler().write(
                [
                    "from_id": id,
                    "into": zip(event.into?.ids ?? [], sections).map { child, sections in
                        ["id": child, "title": child, "summary": child, "tags": ["tech"], "sections": sections]
                    },
                    "remainder": ["keep": event.keep ?? false]
                ],
                context,
                db
            )
        }
    }
    
    private func record(
        _ command: RetrievalCommand,
        _ ids: [String],
        _ event: ConformanceCase.Event,
        _ db: StoreTransaction,
        at now: Int
    ) throws {
        try RecordEventOperation(
            kind: .retrieval,
            payload: EventPayload(command: command, ["hit_ids": JSONValue(ids)]).json,
            sessionId: event.session,
            ts: now
        )
            .execute(db)
    }
    
    private func takeUp(_ db: StoreTransaction, at now: Int) throws {
        try ActivityWindowDeriver(windowGapSec: home.activationTuning.windowGapSec).derive(db)
        try LinkLearner(home.brain).learn(db, now: now)
        _ = try LinkWriter(plasticity: home.plasticity).removeForgotten(db, at: now)
    }
    
    private func weigh(_ pair: [String], _ db: StoreTransaction, at now: Int) throws -> Double {
        try takeUp(db, at: now)
        
        return try LinkReader(plasticity: home.plasticity)
            .pairs(db, touching: [pair[0]], at: now)
            .first { weight in weight.other(than: pair[0]) == pair[1] }?
            .weight ?? 0
    }
}
