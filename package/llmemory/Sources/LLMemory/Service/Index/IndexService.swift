//
//  IndexService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

public struct IndexService: IndexServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let keywords: any KeywordExtracting
    
    private let indexer = Indexer()
    private let verifier = IndexVerifier()
    
    /// The enrichment keys and defaults have one owner; this resolves them
    /// from this brain each time they are needed.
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
        // The scan must run inside `storage.write`. Orphan detection compares scanned paths with DB rows. A scan taken
        // before the lock could miss a note committed meanwhile and treat its file as gone. This holds the lock longer,
        // and that cost is accepted.
        try await storage.write { db in
            try indexer.reconcile(
                brain,
                db,
                scan: try indexer.scan(brain),
                rebuild: rebuild,
                now: Int(Date().timeIntervalSince1970)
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
        try await storage.readNotes { db in try verifier.verify(db, brain, level: level) }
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
