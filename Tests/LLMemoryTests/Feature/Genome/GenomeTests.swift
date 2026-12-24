//
//  GenomeTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLite
@testable import LLMemory

// The genome holds this brain's plasticity parameters. Values resolve through a fixed precedence,
// and a value changes only through `set_gene`.
@Suite("Genome Tests", .serialized)
struct GenomeTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    // The shadow replay borrows a value the genome does not hold. It used to
    // borrow it through a process-wide task-local, which meant every Genes in
    // the task saw it — including another brain's.
    @Test("a borrowed gene value belongs to the replay, not to the brain that lent it")
    func shadowValueDoesNotEscapeTheReplay() throws {
        // Given
        let baseline = home.genes.double("related.expand_hops")

        // When
        let shadowed = home.genes.shadowing("related.expand_hops", baseline + 1)

        // Then
        #expect(shadowed.double("related.expand_hops") == baseline + 1)
        #expect(shadowed.source("related.expand_hops") == "shadow")
        #expect(home.genes.double("related.expand_hops") == baseline,
            "the lending brain's genome must be untouched")
        #expect(home.brain.genes.double("related.expand_hops") == baseline)
    }

    @Test("a shadowed brain tunes only the work it was handed to, and never its own")
    func shadowValueTravelsWithTheTuning() throws {
        // Given
        let baseline = home.genes.double("related.expand_hops")

        // When
        let shadow = home.brain.shadowing(gene: "related.expand_hops", value: baseline + 1)

        // Then
        #expect(RetrievalTuning(shadow.genes).expandHops == Int(baseline) + 1)
        #expect(RetrievalTuning(home.brain.genes).expandHops == Int(baseline),
            "the brain it was derived from must still read its own value")
    }

    @Test("a gene with no row reads as wild-type, config beats wild-type, and a genome row beats both")
    func valueResolution() async throws {
        // Then — no row anywhere.
        #expect(home.genes.double("links.sibling_rank_weight") == 0.3)
        #expect(home.genes.source("links.sibling_rank_weight") == "wild_type")
        
        // When — a legacy config value exists.
        try await Config.set(home.session, "priming.weight", value: 0.8)
        
        // Then
        #expect(home.genes.double("priming.weight") == 0.8)
        #expect(home.genes.source("priming.weight") == "config")
        
        // When — the genome itself carries a value.
        try home.write { database in
            try GenomeWriter(config: home.config).set(
                StoreTransaction(database),
                geneId: "priming.weight", value: 0.9, cause: "set_gene",
                ts: 1
            )
        }
        
        // Then
        #expect(home.genes.double("priming.weight") == 0.9)
        #expect(home.genes.source("priming.weight") == "genome")
    }
    
    @Test("set_gene enforces bounds, refuses an unknown gene, and resets to wild-type without a value")
    func setGeneOp() async throws {
        // When
        let outOfBounds = home.apply(["op": "set_gene", "gene": "links.sibling_rank_weight", "value": 5.0])
        let unknown = home.apply(["op": "set_gene", "gene": "no.such.gene", "value": 0.5])
        let accepted = home.apply([
            "op": "set_gene", "gene": "links.sibling_rank_weight", "value": 0.2, "reason": "test"
        ])
        
        // Then
        #expect(outOfBounds.status != "ok")
        #expect(unknown.status != "ok")
        #expect(accepted.status == "ok")
        #expect(home.genes.double("links.sibling_rank_weight") == 0.2)
        
        let history = try await home.genomeService.history(gene: "links.sibling_rank_weight", limit: 5)
        
        #expect(history.first?.cause == "set_gene", "every change must leave provenance")
        
        // When — value omitted.
        let reset = home.apply(["op": "set_gene", "gene": "links.sibling_rank_weight"])
        
        // Then
        #expect(reset.status == "ok")
        #expect(home.genes.double("links.sibling_rank_weight") == 0.3)
    }
    
    @Test("integer genes reject a fraction, and a boolean is not a number")
    func writeDoorGuards() {
        // When
        let fraction = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 1.5])
        let boolean = home.apply(["op": "set_gene", "gene": "priming.weight", "value": true])
        
        // Then
        #expect(fraction.status != "ok")
        #expect(boolean.status != "ok")
    }

    // Refusing a bool by asking `raw is Bool` refuses the integers 0 and 1 with
    // it — that question is answered by value, not by type, and an integer gene
    // whose bound is 0 or 1 would become unsettable.
    @Test("an integer gene takes an integer value, including one at its bound")
    func writeDoorTakesIntegers() {
        // When
        let one = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 1])
        let zero = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 0])

        // Then
        #expect(one.status == "ok", "unexpected: \(one.error)")
        #expect(zero.status == "ok", "unexpected: \(zero.error)")
    }
    
    @Test("a stale watermark cache cannot cause a second derivation of the same events")
    func crossProcessWatermark() throws {
        // Given
        home.createNote(id: "n1")
        
        try home.write { database in
            try recordRetrieval(database, timestamp: 3_000_000, hitIds: ["n1"])
            
            _ = try ActivityWindowDeriver(windowGapSec: home.activationTuning.windowGapSec).derive(StoreTransaction(database))
        }
        
        // When — the cache is rewound the way a second process would see it.
        home.brain.plantStaleConfigValue("activation.derive_watermark", value: "0")
        
        try home.write { database in
            let result = try ActivityWindowDeriver(windowGapSec: home.activationTuning.windowGapSec).derive(StoreTransaction(database))
            
            // Then
            #expect(result.eventsConsumed == 0, "the cursor is read from the row, not from the cache")
        }
        
        let hits = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM retrieval_hits") ?? 0
        }
        
        #expect(hits == 1)
    }
    
    @Test("a shadow replay isolates the gene change — the same value changes nothing, and it never commits")
    func shadowReplay() async throws {
        // Given
        home.createNote(
            id: "alpha-note", title: "alpha topic", summary: "alpha things",
            content: "## A\nalpha alpha content\n"
        )
        home.createNote(
            id: "beta-note", title: "beta topic", summary: "beta things",
            content: "## A\nbeta beta content\n"
        )
        
        try home.write { database in
            try recordRetrieval(database, timestamp: home.now - 60, hitIds: ["alpha-note"], query: "alpha")
        }
        
        // When
        let unchanged = try await home.genomeService.shadow(
            gene: "priming.weight", value: home.genes.double("priming.weight"), limit: 10, sampleDiffs: 5
        )
        
        // Then
        #expect(unchanged.queriesReplayed == 1)
        #expect(unchanged.queriesChanged == 0)
        await #expect(throws: GenomeWriteError.self) {
            _ = try await home.genomeService.shadow(
                gene: "priming.weight", value: 99, limit: 10, sampleDiffs: 5
            )
        }
        #expect(home.genes.source("priming.weight") == "wild_type", "a shadow run must not write the gene")
    }
    
    // MARK: - Private
    // Retrieval events are what the genome observes. Written straight into the table so a test can lay
    // down a shaped history without performing the retrievals that would have produced it.
    private func recordRetrieval(
        _ database: Database,
        timestamp: Int,
        hitIds: [String],
        query: String? = nil
    ) throws {
        var payload: [String: Any] = ["cmd": "search", "hit_ids": hitIds, "expand_ids": [String]()]
        
        if let query {
            payload["query"] = query
            payload["limit"] = 5
        }
        
        let json = String(data: try JSONSerialization.data(withJSONObject: payload), encoding: .utf8)!
        
        try database.execute(
            sql: "INSERT INTO events (ts, kind, session_id, payload) VALUES (?, 'retrieval', NULL, ?)",
            arguments: [timestamp, json]
        )
    }
}
