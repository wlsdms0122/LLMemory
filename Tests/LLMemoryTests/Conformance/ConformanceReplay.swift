//
//  ConformanceReplay.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLite
import Testing
@testable import LLMemory

/// Does to a brain what a case says was done, and stops at each time the case expects something.
struct ConformanceReplay {
    // MARK: - Property
    /// Later than any time the setup runs at, so that what the setup takes up is before the case.
    private static let start = 2_000_000_000
    
    let home: MemoryHome
    
    // MARK: - Initializer
    // MARK: - Public
    /// `check` is given the time as the brain knows it, with every closed window taken up.
    func run(
        _ sut: ConformanceCase,
        check: (ConformanceCase.Expectation, StoreTransaction, Int) throws -> Void
    ) throws {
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
        for note in sut.notes ?? [] {
            #expect(home.createNote(id: note.id, title: note.title, summary: note.summary, content: note.text).status == "ok")
            
            guard let terms = note.terms else { continue }
            
            #expect(home.apply(["op": "add_retrieval_terms", "id": note.id, "kind": "cue", "terms": terms]).status == "ok")
        }
        try home.write { database in try database.execute(sql: "DELETE FROM events") }
        
        var events = sut.events[...]
        
        for expectation in sut.expect {
            while let event = events.first, event.at <= expectation.at {
                try home.write { database in try perform(event, database) }
                events.removeFirst()
            }
            
            try home.write { database in
                let db = StoreTransaction(database)
                let now = Self.start + expectation.at
                
                try takeUp(db, at: now)
                try check(expectation, db, now)
            }
        }
    }
    
    // MARK: - Private
    private func perform(_ event: ConformanceCase.Event, _ database: Database) throws {
        let db = StoreTransaction(database)
        let now = Self.start + event.at
        let writer = LinkWriter(plasticity: home.plasticity)
        
        if let id = event.stale {
            try database.execute(sql: "UPDATE notes SET stale = 1 WHERE id = ?", arguments: [id])
        }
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
            try apply(
                [
                    "op": "merge_notes",
                    "into_id": event.into?.ids.first ?? "",
                    "from_ids": [id],
                    "merged_content": "## A\nmerged\n",
                    "summary": "merged",
                    "tags": ["tech"]
                ],
                db,
                at: now
            )
        }
        if let id = event.split {
            let sections = event.keep == true ? [["## A"], ["## B"]] : [["## A"], ["## B", "## C"]]
            
            try apply(
                [
                    "op": "split_note",
                    "from_id": id,
                    "into": zip(event.into?.ids ?? [], sections).map { child, sections in
                        ["id": child, "title": child, "summary": child, "tags": ["tech"], "sections": sections]
                    },
                    "remainder": ["keep": event.keep ?? false]
                ],
                db,
                at: now
            )
        }
        if let id = event.rename {
            try apply(["op": "migrate_note", "id": id, "new_id": event.into?.ids.first ?? ""], db, at: now)
        }
        for (gene, value) in event.parameters ?? [:] {
            try apply(["op": "set_gene", "gene": gene, "value": value], db, at: now)
        }
    }
    
    /// Changes a note the way every caller does.
    private func apply(_ operation: [String: Any], _ db: StoreTransaction, at now: Int) throws {
        let result = home.operationsEngine.apply(db, ["ops": [operation], "rationale": "case"], at: now)
        
        #expect(result.status == "ok", "\(operation["op"] ?? ""): \(result.error ?? "")")
        try home.brain.loadCommitted(db)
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
        let learner = LinkLearner(home.brain)
        
        try learner.learn(db, now: now)
        _ = try learner.removeForgotten(db, now: now)
    }
}
