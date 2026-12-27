//
//  EnrichmentService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Enrichment-domain service — observation of the semantic layer (terms,
/// assoc edges and who proposed them).
public struct EnrichmentService: EnrichmentServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext) {
        self.storage = storage
        self.brain = brain
    }
    
    // MARK: - Public
    public func status() async throws -> EnrichmentStatus {
        try await storage.read { db in try status(db) }
    }
    
    func status(_ db: StoreTransaction) throws -> EnrichmentStatus {
        let plasticity = LinkPlasticity(brain.genes)
        let links = LinkReader(plasticity: plasticity)
        let now = Int(Date().timeIntervalSince1970)
        let assocLinks = try links.links(db, kind: .assoc, at: now).map(\.link)
        let followed = try links.pairs(db, at: now)
            .filter { pair in pair.weight >= plasticity.neighborFloor }
            .reduce(into: [String: Set<String>]()) { followed, pair in
                followed[pair.first, default: []].insert(pair.second)
            }
        let active = assocLinks.count { link in followed[link.src]?.contains(link.dst) ?? false }
        
        return EnrichmentStatus(
            termCounts: try CountRetrievalTermsOperation().execute(db),
            assocTotal: assocLinks.count,
            assocActive: active,
            assocDormant: assocLinks.count - active,
            provenanceStats: Dictionary(grouping: assocLinks) { link in link.provenance ?? "(none)" }
                .sorted { lhs, rhs in lhs.key < rhs.key }
                .map { provenance, links in
                    EnrichmentStatus.ProvenanceStat(provenance: provenance, assocEdges: links.count)
                }
        )
    }
    
    // MARK: - Private
}
