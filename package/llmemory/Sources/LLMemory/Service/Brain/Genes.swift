//
//  Genes.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// The parameters of a brain. Code declares each gene, its bounds and its wild type. A brain's values live in its DB and
/// are read here from a cache loaded from committed state at boot and after every write scope. Only the loader writes
/// the cache, so it is never ahead of the DB and never holds a one-execution value. To read a value you are writing,
/// use `FetchGeneValueOperation`.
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
        Gene(id: "related.similar_limit", wildType: 5, min: 2, max: 12, integer: true,
             summary: "how many rows `similar` of related has"),
        Gene(id: "related.expand_hops", wildType: 1, min: 0, max: 2, integer: true,
             summary: "how many links away `linked` of related reaches"),
        Gene(id: "links.half_life_days", wildType: 7, min: 1, max: 90,
             summary: "days in which an unused learned link loses half its strength"),
        Gene(id: "links.read_gain", wildType: 3, min: 0.5, max: 6,
             summary: "evidence one activity window gives to each note read in it, and a proposal of confidence 1 to its pair"),
        Gene(id: "links.forget_floor", wildType: 0.05, min: 0.01, max: 0.1,
             summary: "a learned link that weighs less is forgotten"),
        Gene(id: "links.neighbor_floor", wildType: 0.5, min: 0.1, max: 0.95,
             summary: "the least a link weighs to be followed"),
        Gene(id: "candidates.missing_edge.fts_bm25", wildType: -70.0, min: -200.0, max: -10.0,
             summary: "bm25 from which a note with no links is offered a missing_edge"),
        Gene(id: "activation.window_gap_sec", wildType: 900, min: 60, max: 7200, integer: true,
             summary: "seconds of silence that end an activity window; the record keeps what it was cut by"),
        Gene(id: "record.retention_days", wildType: 180, min: 30, max: 3650, integer: true,
             summary: "days a retrieval is kept after the last one of its activity window"),
        Gene(id: "lifecycle.retention_days", wildType: 180, min: 30, max: 3650, integer: true,
             summary: "days an event of a note is kept"),
        Gene(id: "eager.max_count", wildType: 20, min: 0, max: 200, integer: true,
             summary: "the most notes that may be eager"),
        Gene(id: "enrich.max_terms_per_op", wildType: 12, min: 1, max: 100, integer: true,
             summary: "the most retrieval terms one add_retrieval_terms may propose"),
        Gene(id: "enrich.roundtrip_topk", wildType: 10, min: 1, max: 100, integer: true,
             summary: "how far down a search for a proposed term its note may stand"),
        Gene(id: "enrich.idf_df_ceiling", wildType: 0.25, min: 0.01, max: 1,
             summary: "the share of notes past which a proposed term is too common"),
        Gene(id: "split.min_words", wildType: 400, min: 50, max: 10_000, integer: true,
             summary: "words from which a note is offered for a split"),
        Gene(id: "split.min_sections", wildType: 4, min: 2, max: 50, integer: true,
             summary: "sections from which a note is offered for a split"),
        Gene(id: "split.min_tag_diversity", wildType: 3, min: 0, max: 10, integer: true,
             summary: "tags from which a note is offered for a split"),
        Gene(id: "candidates.cluster.max_size", wildType: 12, min: 2, max: 100, integer: true,
             summary: "the most notes a cluster is offered with"),
        Gene(id: "lint.oversized_words", wildType: 2_000, min: 200, max: 100_000, integer: true,
             summary: "words from which a note may be too many at once"),
        Gene(id: "lint.growth_min_dated_sections", wildType: 8, min: 2, max: 100, integer: true,
             summary: "dated sections from which a note is taken to grow without end"),
        Gene(id: "lint.fragment_min_family", wildType: 3, min: 2, max: 50, integer: true,
             summary: "notes with one stem from which they are a family"),
        Gene(id: "habituation.word_growth", wildType: 0.5, min: 0, max: 10,
             summary: "how much longer a note has to be before a finding dismissed on it comes back"),
        Gene(id: "habituation.section_growth", wildType: 2, min: 0, max: 50,
             summary: "how many more sections it has to have, which brings the finding back too"),
        Gene(id: "habituation.growth_factor", wildType: 1.5, min: 1, max: 10,
             summary: "what each further dismissal multiplies both by")
    ]
    
    /// This brain's committed genome state, warmed at boot and at the end of
    /// every write scope, so it is never ahead of the database.
    private let cache: ParameterCache
    
    /// Gene values for one execution only, such as a shadow replay. They are held in this value and not in the shared
    /// cache, so only code handed this value sees them.
    private let candidates: [String: Double]
    
    // MARK: - Initializer
    init(cache: ParameterCache, candidates: [String: Double] = [:]) {
        self.cache = cache
        self.candidates = candidates
    }
    
    // MARK: - Public
    public static func gene(_ id: String) -> Gene? {
        catalog.first { gene in gene.id == id }
    }
    
    public func double(_ id: String) -> Double {
        guard let gene = Self.gene(id) else {
            assertionFailure("undeclared gene: \(id)")
            
            return 0
        }
        
        return resolve(gene, stored: cache.geneValue(id)).value
    }
    
    public func int(_ id: String) -> Int {
        Int(double(id).rounded())
    }
    
    public func source(_ id: String) -> String {
        guard let gene = Self.gene(id) else { return "wild_type" }
        
        return resolve(gene, stored: cache.geneValue(id)).source
    }
    
    /// Returns why the catalog refuses this value, or nil if it is admitted. A nil `value` only checks that the gene
    /// exists. Every caller that decides admissibility must ask here, so that separate copies of the bounds checks
    /// cannot drift apart.
    static func rejection(_ id: String, value: Double?) -> GenomeWriteError? {
        guard let gene = Self.gene(id) else { return .unknownGene(id) }
        
        guard let value else { return nil }
        
        guard value >= gene.min && value <= gene.max else {
            return .outOfBounds(id, value, gene)
        }
        
        if gene.integer && value != value.rounded() { return .notInteger(id, value) }
        
        return nil
    }
    
    /// The same genome answering one gene differently. Whoever holds this
    /// value sees the candidate; whoever holds the original does not, which is
    /// what keeps a replay from leaking into the brain it is measuring.
    func shadowing(_ id: String, _ value: Double) -> Genes {
        Genes(
            cache: cache,
            candidates: candidates.merging([id: value]) { _, new in new }
        )
    }
    
    /// The single place a gene's value and source are resolved, so the two cannot disagree. A candidate outranks
    /// `stored`, the genome table value, which outranks the wild type. `stored` is a parameter because the list
    /// reports committed state from its own snapshot and must not consult the cache.
    func resolve(_ gene: Gene, stored: Double?) -> (value: Double, source: String) {
        if let candidate = candidates[gene.id] { return (candidate, "shadow") }
        
        if let stored { return (stored, "genome") }
        
        return (gene.wildType, "wild_type")
    }
    
    // MARK: - Private
}
