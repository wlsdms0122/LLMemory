//
//  GenomeService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Genome-domain service for the gene catalog, mutation history and offline reranking. Admissible values are decided by
/// `Genes.rejection` and writes belong to `GenomeWriter`.
public struct GenomeService: GenomeServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let keywords: any KeywordExtracting
    let entities: any EntityHinting
    
    // MARK: - Initializer
    init(
        storage: any StoreAccessible,
        brain: BrainContext,
        keywords: any KeywordExtracting,
        entities: any EntityHinting
    ) {
        self.storage = storage
        self.brain = brain
        self.keywords = keywords
        self.entities = entities
    }
    
    // MARK: - Public
    /// Fetches stored values on every call and leaves the brain's cache untouched. Only gated writers warm the cache,
    /// so the read path must not.
    public func list() async throws -> [GeneListRow] {
        catalogRows(brain.genes, values: try await storage.run(FetchGenomeValuesOperation()))
    }
    
    public func history(
        gene: String?,
        limit: Int
    ) async throws -> [GeneHistoryRow] {
        try await storage.run(FetchGenomeEventsOperation(geneId: gene, limit: limit))
            .map { event in
                GeneHistoryRow(
                    geneId: event.geneId,
                    oldValue: event.oldValue,
                    newValue: event.newValue,
                    cause: event.cause,
                    detail: event.detail,
                    at: event.at
                )
            }
    }
    
    /// Replays logged retrievals against the current corpus under a candidate gene value. The candidate must never
    /// reach the brain's cache. It only feeds the replay's tuning, so concurrent readers of this brain cannot see it
    /// and nothing needs restoring.
    public func shadow(
        gene: String,
        value: Double,
        limit: Int,
        sampleDiffs: Int
    ) async throws -> GenomeShadowResult {
        if let rejection = Genes.rejection(gene, value: value) { throw rejection }
        
        let replay = RetrievalReplay(
            log: RetrievalLog(brain),
            baseline: RetrievalTuning(brain.genes),
            candidate: RetrievalTuning(brain.shadowing(gene: gene, value: value).genes),
            keywords: keywords,
            entities: entities
        )
        let outcome = try await storage.read { db in
            try replay.run(
                db,
                limit: limit,
                sampleDivergences: sampleDiffs,
                at: Int(Date().timeIntervalSince1970)
            )
        }
        
        return GenomeShadowResult(
            gene: gene,
            baselineValue: brain.genes.double(gene),
            candidateValue: value,
            queriesReplayed: outcome.replayed,
            queriesChanged: outcome.changed,
            diffs: outcome.divergences.map { divergence in
                let baseline = Set(divergence.baseline)
                let candidate = Set(divergence.candidate)
                
                return GenomeShadowResult.QueryDiff(
                    query: divergence.query,
                    baseline: divergence.baseline,
                    candidate: divergence.candidate,
                    entered: divergence.candidate.filter { id in !baseline.contains(id) },
                    dropped: divergence.baseline.filter { id in !candidate.contains(id) }
                )
            }
        )
    }
    
    // MARK: - Private
    /// Takes stored values as an argument so the list reports committed state, not the process cache. `Genes.resolve`
    /// alone decides which value wins and how its source is named.
    private func catalogRows(_ genes: Genes, values: [String: Double]) -> [GeneListRow] {
        Genes.catalog.map { gene in
            let resolved = genes.resolve(gene, stored: values[gene.id])
            
            return GeneListRow(
                id: gene.id,
                value: resolved.value,
                wildType: gene.wildType,
                min: gene.min,
                max: gene.max,
                source: resolved.source,
                summary: gene.summary
            )
        }
    }
}
