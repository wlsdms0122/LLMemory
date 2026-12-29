//
//  ConformanceReplay.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// Does to a brain what a case says was done, and stops at each time the case expects something.
struct ConformanceReplay {
    // MARK: - Property
    /// Later than any time the setup runs at, so that what the setup takes up is before the case.
    static let start = 2_000_000_000
    
    let home: MemoryHome
    
    // MARK: - Initializer
    // MARK: - Public
    /// `check` is given the time as the brain knows it, with every closed window taken up. What is asked of the record is
    /// checked before upkeep has removed anything as well.
    func run(
        _ sut: ConformanceCase,
        check: (ConformanceCase.Expectation, StoreTransaction, Int) throws -> Void
    ) throws {
        for (gene, value) in sut.parameters ?? [:] {
            #expect(home.apply(["op": "set_gene", "gene": gene, "value": value]).status == "ok")
        }
        for id in sut.noteIds.sorted() {
            home.createNote(id: id, content: "## A\nfirst part of \(id)\n## B\nsecond part of \(id)\n## C\nrest of \(id)\n")
        }
        for note in sut.notes ?? [] {
            #expect(home.createNote(id: note.id, title: note.title, summary: note.summary, tags: note.tags, content: note.text).status == "ok")
            
            if let actions = note.governs {
                #expect(home.apply(["op": "set_frontmatter", "id": note.id, "fields": ["governs": actions]]).status == "ok")
            }
            if let entities = note.entities {
                #expect(home.apply(["op": "set_frontmatter", "id": note.id, "fields": ["entities": entities]]).status == "ok")
            }
            if let terms = note.terms {
                #expect(home.apply(["op": "add_retrieval_terms", "id": note.id, "kind": "cue", "terms": terms]).status == "ok")
            }
        }
        try home.write { database in try database.execute(sql: "DELETE FROM reminders") }
        
        var events = sut.events[...]
        
        for expectation in sut.expect {
            while let event = events.first, event.at <= expectation.at {
                try home.write { database in try perform(event, database) }
                events.removeFirst()
            }
            
            try home.write { database in
                let db = StoreTransaction(database)
                let now = Self.start + expectation.at
                
                try LinkLearner(home.brain).learn(db, now: now)
                if expectation.record != nil { try check(expectation, db, now) }
                try takeUp(db, at: now)
                try check(expectation, db, now)
            }
        }
    }
    
    func weight(of pair: [String], _ db: StoreTransaction, at now: Int) throws -> Double {
        try LinkReader(plasticity: home.plasticity)
            .pairs(db, touching: [pair[0]], at: now)
            .first { weight in weight.other(than: pair[0]) == pair[1] }?
            .weight ?? 0
    }
    
    func search(_ db: StoreTransaction, _ text: String, limit: Int) throws -> [SearchRow] {
        try NoteSearcher(keywords: FrequencyKeywordExtractor())
            .search(db, query: text, limit: limit)
    }
    
    // MARK: - Private
    private func perform(_ event: ConformanceCase.Event, _ database: Database) throws {
        let db = StoreTransaction(database)
        let now = Self.start + event.at
        
        if let id = event.stale {
            try apply(["op": "invalidate", "id": id, "reason": event.reason ?? "case"], event, db, at: now)
        }
        if let path = event.write { try write(event, at: path, written: Self.start + (event.written ?? event.at)) }
        if let path = event.remove { try FileManager.default.removeItem(at: home.url.appendingPathComponent(path)) }
        if let reading = event.reading { try read(reading, event, db, at: now) }
        if let ids = event.read, event.recorded != false {
            if let opened = try open(ids, event, db) { try record(opened, db, at: now) }
        }
        if let ids = event.show, event.recorded != false { try show(ids, event, db, at: now) }
        if event.recorded != false {
            if let text = event.ask {
                let asked = try home.retrievalService
                    .search(db, query: text, sessionId: SessionId(event.session), at: now)
                
                try record(asked.record, db, at: now)
            }
            if let text = event.relate {
                let asked = try home.retrievalService
                    .related(db, text: text, kind: nil, sessionId: SessionId(event.session), includeBodies: false, at: now)
                
                try record(asked.record, db, at: now)
            }
            if let id = event.near { try near(id, event, db, at: now) }
        }
        if event.upkeep == true { try takeUp(db, at: now) }
        if let pair = event.propose {
            var operation: [String: Any] = ["op": "propose_link", "src": pair[0], "dst": pair[1], "kind": "assoc"]
            operation["confidence"] = event.confidence
            operation["provenance"] = event.provenance
            
            try apply(operation, event, db, at: now)
        }
        if let provenance = event.withdraw {
            try apply(["op": "purge_enrichment", "provenance": provenance], event, db, at: now)
        }
        if let pair = event.assert {
            try assert(pair, try #require(LinkKind(rawValue: event.kind ?? "")), event, db, at: now)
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
                event,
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
                    "remainder": ["keep": event.keep ?? false],
                    "routing": (event.give ?? [:]).map { other, targets in
                        ["type": "link", "kind": "assoc", "neighbor": other, "to": targets] as [String: Any]
                    }
                ],
                event,
                db,
                at: now
            )
        }
        if let id = event.rename {
            try apply(["op": "migrate_note", "id": id, "new_id": event.into?.ids.first ?? ""], event, db, at: now)
        }
        if let id = event.delete {
            try apply(["op": "delete_note", "id": id, "reason": "case", "force": event.insist ?? false], event, db, at: now)
        }
        for (id, priority) in [(event.eager, "eager"), (event.lazy, "lazy")] {
            guard let id else { continue }
            
            try apply(["op": "set_frontmatter", "id": id, "fields": ["priority": priority]], event, db, at: now)
        }
        if let id = event.set {
            let fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(event.fields ?? [:]))
            
            try apply(["op": "set_frontmatter", "id": id, "fields": fields], event, db, at: now)
        }
        if let id = event.govern {
            try apply(["op": "set_frontmatter", "id": id, "fields": ["governs": event.actions ?? []]], event, db, at: now)
        }
        if let subject = event.dismiss {
            // What a finding about no note is about has a colon, which no id does.
            var operation: [String: Any] = [
                "op": "dismiss_candidate", subject.contains(":") ? "target" : "id": subject, "kind": event.finding ?? ""
            ]
            operation["finding"] = event.message
            operation["reason"] = event.reason
            
            let result = try apply(operation, event, db, at: now)
            
            #expect(result.standingFlags.map { flag in ConformanceCase.Flag(kind: flag.kind, reason: flag.reason) } == event.flags ?? [])
        }
        if let id = event.flag {
            try apply(["op": "flag", "id": id, "kind": event.kind ?? "", "reason": event.reason ?? ""], event, db, at: now)
        }
        if event.rebuild == true {
            let indexer = Indexer()
            
            _ = try indexer.reconcile(home.brain, db, scan: try indexer.scan(home.brain), rebuild: true, now: now)
        }
        for (gene, value) in event.parameters ?? [:] {
            try apply(["op": "set_gene", "gene": gene, "value": value], event, db, at: now)
        }
    }
    
    private func open(_ ids: [String], _ event: ConformanceCase.Event, _ db: StoreTransaction) throws -> RetrievalRecord? {
        let notes = home.notesService
        let sessionId = SessionId(event.session)
        
        if let sections = event.sections {
            return try notes.getSections(db, id: ids[0], sections: sections, sessionId: sessionId).record
        }
        if let budget = event.budget {
            return try notes.getBudget(db, id: ids[0], budget: budget, sessionId: sessionId).record
        }
        if event.contents == true { return try notes.toc(db, id: ids[0], sessionId: sessionId).record }
        
        if event.frame == true { return try notes.template(db, id: ids[0], sessionId: sessionId).record }
        
        return try notes.get(db, ids: ids, sessionId: sessionId).record
    }
    
    /// Writes a file as its user would, past everything that writes one for them.
    private func write(_ event: ConformanceCase.Event, at path: String, written: Int) throws {
        let file = home.url.appendingPathComponent(path)
        let contents = try event.base64.map { text in try #require(Data(base64Encoded: text)) }
            ?? Data(try #require(event.content).utf8)
        
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        
        // Foundation decomposes a name that is not ASCII, and a case is about the file that has the name it writes.
        let handle = try #require(fopen("\(file.deletingLastPathComponent().path)/\(path.split(separator: "/").last ?? "")", "w"))
        #expect(contents.withUnsafeBytes { bytes in fwrite(bytes.baseAddress, 1, bytes.count, handle) } == contents.count)
        #expect(fflush(handle) == 0)
        
        let time = timeval(tv_sec: written, tv_usec: 0)
        #expect(futimes(fileno(handle), [time, time]) == 0)
        fclose(handle)
    }
    
    private func read(
        _ reading: ConformanceCase.Reading,
        _ event: ConformanceCase.Event,
        _ db: StoreTransaction,
        at now: Int
    ) throws {
        let indexer = Indexer()
        var faults: [NoteFileFault] = []
        var strays: [String] = []
        var isRefused = false
        
        switch reading {
        case .all:
            do {
                let result = try indexer.reconcile(home.brain, db, scan: try indexer.scan(home.brain), rebuild: false, now: now)
                
                (faults, strays) = (result.faults, result.strays)
            } catch {
                isRefused = true
            }
        
        case let .some(paths):
            for outcome in try indexer.reindexFiles(db, home.brain, filePaths: paths) {
                switch outcome.result {
                case let .reindexed(_, _, found): faults += found
                case .failure: isRefused = true
                }
            }
        }
        
        #expect(isRefused == (event.refused == true))
        #expect(faults.map { fault in ConformanceCase.Fault(path: fault.path, line: fault.fault.line) } == event.faults ?? [])
        #expect(strays.map { path in Array(path.utf8) } == (event.strays ?? []).map { path in Array(path.utf8) })
    }
    
    /// Changes a note the way every caller does.
    @discardableResult
    private func apply(
        _ operation: [String: Any],
        _ event: ConformanceCase.Event,
        _ db: StoreTransaction,
        at now: Int
    ) throws -> OperationsResult {
        let result = home.operationsEngine.apply(db, ["ops": [operation], "rationale": "case"], sessionId: SessionId(event.session), at: now)
        
        #expect((result.status == "ok") != (event.refused == true), "\(operation["op"] ?? ""): \(result.error)")
        
        if let given = event.given { #expect(result.governedBy.map(\.id) == given) }
        
        try home.brain.loadCommitted(db)
        
        return result
    }
    
    /// Asserts a link by what makes one of its kind. Siblings come of a split, so they are written as one leaves them.
    private func assert(
        _ pair: [String],
        _ kind: LinkKind,
        _ event: ConformanceCase.Event,
        _ db: StoreTransaction,
        at now: Int
    ) throws {
        if kind == .sibling {
            return try InsertLineageLinkOperation(source: pair[0], destination: pair[1], kind: kind, now: now).execute(db)
        }
        guard kind == .reference else {
            try apply(
                ["op": "link_lineage", "src": pair[0], "dst": pair[1], "kind": kind.rawValue],
                event,
                db,
                at: now
            )
            return
        }
        
        try apply(
            ["op": "patch_section", "id": pair[0], "section": "## A", "action": "append", "content": "[[\(pair[1])]]"],
            event,
            db,
            at: now
        )
    }
    
    /// Has the notes shown in the answer to a search that this brain did not work out.
    private func show(_ ids: [String], _ event: ConformanceCase.Event, _ db: StoreTransaction, at now: Int) throws {
        let shown = RetrievalRecord(
            sessionId: SessionId(event.session),
            request: .search("", isExpression: false, RetrievalConditions()),
            notes: ids.map { id in RetrievedNote(id, .matched) }
        )
        
        try RetrievalLog(home.brain).append(db, shown, at: now)
    }
    
    private func near(_ id: String, _ event: ConformanceCase.Event, _ db: StoreTransaction, at now: Int) throws {
        let ask = { try home.retrievalService.neighbors(db, id: id, limit: 10, sessionId: SessionId(event.session), at: now) }
        
        guard event.refused != true else {
            #expect(throws: (any Error).self) { try ask() }
            return
        }
        
        try record(ask().record, db, at: now)
    }
    
    private func record(_ record: RetrievalRecord, _ db: StoreTransaction, at now: Int) throws {
        let degraded = try RetrievalRecorder(home.brain).record(db, record, at: now)
        
        #expect(degraded.isEmpty)
    }
    
    private func takeUp(_ db: StoreTransaction, at now: Int) throws {
        let learner = LinkLearner(home.brain)
        
        try learner.learn(db, now: now)
        _ = try learner.removeForgotten(db, now: now)
        _ = try learner.removePastWindows(db, now: now)
    }
}
