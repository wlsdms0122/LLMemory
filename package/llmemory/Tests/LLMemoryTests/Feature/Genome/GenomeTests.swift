//
//  GenomeTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Genome Tests", .serialized)
struct GenomeTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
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
    }
    
    @Test("a gene with no row reads as wild-type, and a genome row beats it")
    func valueResolution() throws {
        // Given
        
        // When
        
        // Then
        #expect(home.genes.double("links.sibling_rank_weight") == 0.3)
        #expect(home.genes.source("links.sibling_rank_weight") == "wild_type")
        
        // When
        _ = try home.write { database in
            try GenomeWriter().set(
                StoreTransaction(database),
                geneId: "links.neighbor_floor", value: 0.9, cause: "set_gene",
                at: 1
            )
        }
        
        // Then
        #expect(home.genes.double("links.neighbor_floor") == 0.9)
        #expect(home.genes.source("links.neighbor_floor") == "genome")
    }
    
    @Test("what a shorter gap closes is learned from before the next operation of the request")
    func closedWindowsTeachWithinTheRequest() throws {
        // Given
        for id in ["harbor", "orchard", "lamp"] { home.createNote(id: id) }
        try home.recordReading(of: ["harbor", "orchard", "lamp"], at: home.now - 100)
        
        // When
        let result = home.apply([
            ["op": "set_gene", "gene": "activation.window_gap_sec", "value": 60],
            ["op": "set_frontmatter", "id": "lamp", "fields": ["priority": "eager"]]
        ])
        
        // Then
        let links = try home.read { database in try FetchLinksOperation(kind: .cooccur).execute(database) }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(links.count == 3)
    }
    
    @Test("setting a gene to the value it has leaves when each strength and each cost was set", arguments: [7, nil])
    func sameValueSettlesNothing(value: Int?) throws {
        // Given
        for id in ["harbor", "orchard"] { home.createNote(id: id) }
        
        let time = home.now - 100_000
        
        try home.linkNotes("harbor", "orchard", kind: "cooccur", at: time)
        try home.write { database in
            try ReadingLedger(home.brain).add(StoreTransaction(database), "harbor", words: 9, at: time)
        }
        
        // When
        let result = home.apply(["op": "set_gene", "gene": "links.half_life_days", "value": value.map { days in days as Any } ?? NSNull()])
        
        // Then
        let link = try home.read { database in try FetchLinksOperation(kind: .cooccur).execute(database).first }
        let cost = try home.read { database in try FetchReadingCostsOperation().execute(database).first }
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(link?.strengthenedAt == time)
        #expect(cost?.setAt == time)
    }
    
    @Test("set_gene enforces bounds, refuses an unknown gene, and resets to wild-type without a value")
    func setGeneOperation() async throws {
        // Given
        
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
        
        // When
        let reset = home.apply(["op": "set_gene", "gene": "links.sibling_rank_weight"])
        
        // Then
        #expect(reset.status == "ok")
        #expect(home.genes.double("links.sibling_rank_weight") == 0.3)
    }
    
    @Test("what upkeep judges by is a gene too")
    func upkeepFollowsItsGene() throws {
        // Given
        home.createNote(
            id: "harbor", tags: ["a", "b", "c"],
            content: (1 ... 5).map { index in "## S\(index)\n" + String(repeating: "boat ", count: 30) }.joined(separator: "\n")
        )
        
        let offered = {
            try home.readScope { db in try home.candidateDetector.splitCandidates(db).map(\.id) }
        }
        
        #expect(try offered().isEmpty)
        
        // When
        let result = home.apply(["op": "set_gene", "gene": "split.min_words", "value": 100])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try offered() == ["harbor"])
    }
    
    @Test("integer genes reject a fraction, and a boolean is not a number")
    func writeDoorGuards() {
        // Given
        
        // When
        let fraction = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 1.5])
        let boolean = home.apply(["op": "set_gene", "gene": "links.neighbor_floor", "value": true])
        
        // Then
        #expect(fraction.status != "ok")
        #expect(boolean.status != "ok")
    }
    
    @Test("an integer gene takes an integer value, including one at its bound")
    func writeDoorTakesIntegers() {
        // Given
        
        // When
        let one = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 1])
        let zero = home.apply(["op": "set_gene", "gene": "related.expand_hops", "value": 0])
        
        // Then
        #expect(one.status == "ok", "unexpected: \(one.error)")
        #expect(zero.status == "ok", "unexpected: \(zero.error)")
    }
    
    @Test("a shadow replay under the same value changes nothing, refuses a value out of bounds and writes no gene")
    func shadowReplay() async throws {
        // Given
        home.createNote(id: "harbor", content: "## A\nboats\n")
        
        try home.recordSearch("boats", of: ["harbor"], at: home.now - 60)
        
        // When
        let unchanged = try await home.genomeService.shadow(
            gene: "links.neighbor_floor", value: home.genes.double("links.neighbor_floor"), limit: 10, sampleDiffs: 5
        )
        
        // Then
        #expect(unchanged.queriesReplayed == 1)
        #expect(unchanged.queriesChanged == 0)
        await #expect(throws: GenomeWriteError.self) {
            _ = try await home.genomeService.shadow(
                gene: "links.neighbor_floor", value: 99, limit: 10, sampleDiffs: 5
            )
        }
        #expect(home.genes.source("links.neighbor_floor") == "wild_type", "a shadow run must not write the gene")
    }
    
    @Test("a shadow replay tells the answers that another value would have changed, and how")
    func shadowReplayOfAnotherValue() async throws {
        // Given
        home.createNote(id: "pier", content: "## A\nropes\n")
        home.createNote(id: "harbor", content: "## A\nboats, see [[pier]]\n")
        
        _ = try await home.retrievalService.related(text: "boats", kind: nil, sessionId: nil, includeBodies: false)
        
        try home.recordSearch("boats", of: ["harbor"], at: home.now)
        
        // When
        let result = try await home.genomeService.shadow(gene: "related.expand_hops", value: 0, limit: 10, sampleDiffs: 5)
        
        // Then
        #expect(result.queriesReplayed == 2)
        #expect(result.diffs.map(\.query) == ["related: boats"])
        #expect(result.diffs.first?.baseline == ["harbor", "pier"])
        #expect(result.diffs.first?.candidate == ["harbor"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
