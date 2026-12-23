//
//  EnrichmentService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Enrichment-domain service — observation of the semantic layer (terms,
// assoc edges, vectors, provenance noise).
public struct EnrichmentService: EnrichmentServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext

    // The enrichment keys and defaults have one owner; this resolves them
    // from this brain each time they are needed.
    private var enrichment: EnrichmentTuning { EnrichmentTuning(brain.config) }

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
        let tuning = enrichment
        let neighborFloor = brain.genes.double("links.neighbor_floor")
        let assocLinks = try FetchLinksOperation(kind: .assoc).execute(db)
        let active = assocLinks.count { link in link.weight >= neighborFloor }
        let vectors = try FetchVectorTableInfoOperation().execute(db)
        
        return EnrichmentStatus(
            termCounts: try CountRetrievalTermsOperation().execute(db),
            assocTotal: assocLinks.count,
            assocActive: active,
            assocDormant: assocLinks.count - active,
            vectorsBuiltAt: vectors.builtAt,
            vectorsDim: vectors.dimension,
            noteCount: try CountNotesOperation(stale: false).execute(db),
            vectorCount: vectors.count,
            provenanceStats: try DisagreementReviewer(floor: tuning.disagreeFloor).provenanceStats(db),
            reviewFlagged: try FetchFlaggedNoteIdsOperation(flag: DisagreementReviewer.flagKind).execute(db).count,
            modelAlarmRate: tuning.modelAlarmRate
        )
    }

    // MARK: - Private
}
