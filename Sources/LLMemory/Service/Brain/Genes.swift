//
//  Genes.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

// The plasticity-parameter substrate. The declaration (gene list, bounds,
// wild types) is code-owned and species-level; the per-brain current values
// live in the DB and reach this layer through a cache that is loaded from
// committed state — at boot and at the end of every write scope. The loader is
// its only writer, so it is never ahead of the database and a value that
// belongs to one execution rather than to the brain never lands in it.
//
// A caller that must read a value it is itself writing reads the row
// (FetchGeneValueOperation), not this.
public struct Genes: Sendable {
    public struct Gene: Sendable {
        // MARK: - Property
        public let id: String
        public let wildType: Double
        public let min: Double
        public let max: Double
        public let integer: Bool
        public let summary: String

        // MARK: - Initializer
        init(
            id: String,
            wildType: Double,
            min: Double,
            max: Double,
            integer: Bool = false,
            summary: String
        ) {
            self.id = id
            self.wildType = wildType
            self.min = min
            self.max = max
            self.integer = integer
            self.summary = summary
        }

        // MARK: - Public
        // MARK: - Private
    }

    // MARK: - Property
    public static let catalog: [Gene] = [
        Gene(id: "links.sibling_rank_weight", wildType: 0.3, min: 0.0, max: 1.0,
             summary: "what a sibling link counts for in ranking (as a fact it stays 1)"),
        Gene(id: "priming.weight", wildType: 0.25, min: 0.0, max: 1.0,
             summary: "weight of the words the same session asked for just before (this query's are 1)"),
        Gene(id: "related.similar_limit", wildType: 5, min: 2, max: 12, integer: true,
             summary: "how many rows `similar` and `vector_linked` of related have"),
        Gene(id: "related.expand_hops", wildType: 1, min: 0, max: 2, integer: true,
             summary: "how many links away `linked` of related reaches"),
        Gene(id: "links.half_life_days", wildType: 7, min: 1, max: 90,
             summary: "days in which an unused learned link loses half its strength"),
        Gene(id: "links.read_gain", wildType: 3, min: 0.5, max: 6,
             summary: "evidence one activity window gives to each note read in it"),
        Gene(id: "links.forget_floor", wildType: 0.05, min: 0.01, max: 0.1,
             summary: "a learned link that weighs less is forgotten"),
        Gene(id: "links.neighbor_floor", wildType: 0.5, min: 0.1, max: 0.95,
             summary: "the least a link weighs to be followed"),
        Gene(id: "links.proposed_initial_weight", wildType: 0.35, min: 0.1, max: 0.6,
             summary: "the least a proposed link (assoc) weighs at first"),
        Gene(id: "candidates.missing_edge.vec_cos", wildType: 0.9, min: 0.5, max: 0.99,
             summary: "cosine from which two linked notes are offered a missing_edge"),
        Gene(id: "candidates.missing_edge.fts_bm25", wildType: -70.0, min: -200.0, max: -10.0,
             summary: "bm25 from which a note with no links is offered a missing_edge"),
        Gene(id: "activation.window_gap_sec", wildType: 900, min: 60, max: 7200, integer: true,
             summary: "seconds of silence that end an activity window; the record keeps what it was cut by"),
        Gene(id: "record.retention_days", wildType: 180, min: 30, max: 3650, integer: true,
             summary: "days a retrieval is kept after the last one of its activity window")
    ]

    // This brain's committed genome state, warmed at boot and at the end of
    // every write scope, so it is never ahead of the database.
    private let cache: ParameterCache

    // The configuration this brain falls back to for a gene the genome has
    // no row for.
    private let config: Config

    // A candidate value that belongs to one execution rather than to the
    // brain. It is held here, in the value the execution was handed, so it
    // cannot be read by anyone who was not handed it — the shadow replay
    // borrows a genome, it does not change one.
    private let candidates: [String: Double]

    // MARK: - Initializer
    init(cache: ParameterCache, config: Config, candidates: [String: Double] = [:]) {
        self.cache = cache
        self.config = config
        self.candidates = candidates
    }

    // MARK: - Public
    // The catalogue is species-level — it ships with the binary and is the
    // same for every brain, so it answers without one.
    public static func gene(_ id: String) -> Gene? {
        catalog.first { gene in gene.id == id }
    }

    public func double(_ id: String) -> Double {
        guard let gene = Self.gene(id) else {
            assertionFailure("undeclared gene: \(id)")

            return config.getDouble(id, default: 0)
        }

        return resolve(gene, stored: cache.geneValue(id)).value
    }

    public func int(_ id: String) -> Int {
        Int(double(id).rounded())
    }

    public func source(_ id: String) -> String {
        guard let gene = Self.gene(id) else { return "config" }

        return resolve(gene, stored: cache.geneValue(id)).source
    }

    // Whether the catalog admits this value, answered once. Every caller
    // that decides admissibility asks here — the write operation, the op
    // that must refuse with a sentence before writing, and the shadow replay
    // that only borrows a value. Three copies of the same inequality drift
    // one bound at a time, and the copy that drifts is the one that refuses.
    static func rejection(_ id: String, value: Double?) -> GenomeWriteError? {
        guard let gene = Self.gene(id) else { return .unknownGene(id) }

        guard let value else { return nil }

        guard value >= gene.min && value <= gene.max else {
            return .outOfBounds(id, value, gene)
        }

        if gene.integer && value != value.rounded() { return .notInteger(id, value) }

        return nil
    }

    // The same genome answering one gene differently. Whoever holds this
    // value sees the candidate; whoever holds the original does not, which is
    // what keeps a replay from leaking into the brain it is measuring.
    func shadowing(_ id: String, _ value: Double) -> Genes {
        Genes(
            cache: cache,
            config: config,
            candidates: candidates.merging([id: value]) { _, new in new }
        )
    }

    // The one place a gene value is resolved, so "which value?" and "where
    // from?" cannot disagree. `stored` is the genome-table value — the warmed
    // cache for the readers above, an explicit snapshot for the list, which
    // reports committed state and must not consult a cache to do it. A
    // candidate belongs to this execution and outranks both.
    func resolve(_ gene: Gene, stored: Double?) -> (value: Double, source: String) {
        if let candidate = candidates[gene.id] { return (candidate, "shadow") }

        if let stored { return (stored, "genome") }

        let configured = config.getDouble(gene.id, default: gene.wildType)

        return (configured, configured == gene.wildType ? "wild_type" : "config")
    }

    // MARK: - Private
}
