//
//  EnrichmentService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Reports on the semantic layer: retrieval term counts, assoc edges and the provenance of those edges. An edge counts
/// as active when its effective pair weight reaches `neighborFloor`, and as dormant otherwise.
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
        let associationLinks = try links.links(db, kind: .association, at: now).map(\.link)
        let followed = try links.pairs(db, at: now)
            .filter { pair in pair.weight >= plasticity.neighborFloor }
            .reduce(into: [String: Set<String>]()) { followed, pair in
                followed[pair.first, default: []].insert(pair.second)
            }
        let active = associationLinks.count { link in followed[link.source]?.contains(link.destination) ?? false }
        
        return EnrichmentStatus(
            termCounts: try CountRetrievalTermsOperation().execute(db),
            associationTotal: associationLinks.count,
            associationActive: active,
            associationDormant: associationLinks.count - active,
            provenanceStats: Dictionary(grouping: associationLinks) { link in link.provenance ?? "(none)" }
                .sorted { lhs, rhs in lhs.key < rhs.key }
                .map { provenance, links in
                    EnrichmentStatus.ProvenanceStat(provenance: provenance, associationEdges: links.count)
                }
        )
    }
    
    // MARK: - Private
}
