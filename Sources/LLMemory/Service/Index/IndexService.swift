//
//  IndexService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Index-domain service — the async surfaces the tiers above reach for, over
// the scopes the store opens. What a correct projection of the corpus looks
// like is Indexer's judgement, so these bodies orchestrate it directly: a type
// per body would be a name spelled once, at one call site, forwarding to a
// method that already exists.
public struct IndexService: IndexServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let keywords: any KeywordExtracting

    private let indexer = Indexer()
    private let verifier = IndexVerifier()

    // The enrichment keys and defaults have one owner; this resolves them
    // from this brain each time they are needed.
    private var enrichment: EnrichmentTuning { EnrichmentTuning(brain.config) }

    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext, keywords: any KeywordExtracting) {
        self.storage = storage
        self.brain = brain
        self.keywords = keywords
    }

    // MARK: - Public
    public func build(
        rebuild: Bool
    ) async throws -> Indexer.BuildResult {
        // The scan runs inside the exclusion boundary — orphan judgement
        // compares scanned paths against DB rows, so a scan taken before the
        // lock could mark a concurrently committed note as an orphan and
        // delete it. Atomicity beats lock duration here.
        try await storage.write { db in
            let scan = indexer.scanPending(brain)

            return try indexer.reconcile(
                brain,
                db,
                pending: scan.pending,
                scannedRels: scan.scannedRels,
                rebuild: rebuild,
                now: Int(Date().timeIntervalSince1970),
                fileErrors: scan.errors
            )
        }
    }

    public func reindex(
        filePaths: [String]
    ) async throws -> [Indexer.ReindexOutcome] {
        try await storage.write { db in
            try indexer.reindexFiles(db, brain, filePaths: filePaths)
        }
    }

    public func check(
        level: IntegrityLevel
    ) async throws -> (ok: Bool, msgs: [String]) {
        try await storage.read { db in try verifier.verify(db, brain, level: level) }
    }

    public func buildVectors() async throws -> VectorBuildResult {
        try await storage.write { db in try VectorIndexer(dimension: enrichment.vectorDimension, plasticity: LinkPlasticity(brain.genes)).build(db) }
    }

    public func verifySources() async throws -> SourceVerifyResult {
        try await storage.write { db in try SourceVerifier().verifyAll(db, brain) }
    }

    public func validateTerms(
        rejectStale: Bool
    ) async throws -> ValidateTermsResult {
        try await storage.write { db in
            let validator = TermValidator(keywords: keywords, tuning: enrichment)
            let pass = try validator.validate(db)
            let staleRejected = rejectStale ? try validator.rejectStale(db) : 0
            
            return ValidateTermsResult(
                activated: pass.activated,
                rejected: pass.rejected,
                stillPending: pass.stillPending,
                staleRejected: staleRejected,
                rejectBreakdown: pass.rejectBreakdown
            )
        }
    }

    // MARK: - Private
}
