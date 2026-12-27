//
//  ConsolidateService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Surfaces consolidation candidates, reports on tags and runs the periodic hygiene passes.
public struct ConsolidateService: ConsolidateServiceable {
    // MARK: - Property
    // `CandidateDetector` owns the candidate kinds. These expose them to the surfacing CLI.
    public let candidateRetrievalKinds = CandidateDetector.retrievalKinds
    public let candidateStructuralKinds = CandidateDetector.structuralKinds
    public var candidateValidKinds: [String] { CandidateDetector.validKinds }
    
    let storage: any StoreAccessible
    let brain: BrainContext
    let keywords: any KeywordExtracting
    
    // The enrichment keys and defaults have one owner; this resolves them
    // from this brain each time they are needed.
    var enrichment: EnrichmentTuning { EnrichmentTuning(brain.config) }
    
    private var plasticity: LinkPlasticity { LinkPlasticity(brain.genes) }
    private let detector: CandidateDetector
    
    private let corpus = CorpusReconciler()
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext, keywords: any KeywordExtracting) {
        self.storage = storage
        self.brain = brain
        self.detector = CandidateDetector(brain: brain, keywords: keywords)
        self.keywords = keywords
    }
    
    // MARK: - Public
    public func candidates(
        kinds: [String],
        limit: Int
    ) async throws -> [String: CandidateBatch] {
        // An unknown kind is a caller bug. It throws here so that it cannot pass for an empty result.
        let resolved = try kinds.map { raw in
            guard let kind = CandidateDetector.Kind(rawValue: raw) else {
                throw CandidateError.unknownKind(raw)
            }
            
            return kind
        }
        
        return try await storage.read { db in
            try candidateBatches(db, kinds: resolved, limit: limit)
        }
    }
    
    /// Returns one batch per requested kind, keyed by its raw value. The switch has no `default`, so a new kind does
    /// not compile until it is handled here.
    func candidateBatches(
        _ db: StoreTransaction,
        kinds: [CandidateDetector.Kind],
        limit: Int
    ) throws -> [String: CandidateBatch] {
        var batches: [String: CandidateBatch] = [:]
        
        for kind in kinds {
            switch kind {
            case .split:
                batches[kind.rawValue] = .split(try detector.splitCandidates(db, limit: limit))
            
            case .costly:
                batches[kind.rawValue] = .costly(try detector.costlyCandidates(db, limit: limit))
            
            case .reconsolidate:
                batches[kind.rawValue] = .flagged(try detector.reconsolidateCandidates(db, limit: limit))
            
            case .ripple:
                batches[kind.rawValue] = .flagged(try detector.rippleCandidates(db, limit: limit))
            
            case .clusters:
                batches[kind.rawValue] = .clusters(try detector.clusters(db, limit: limit))
            
            case .missingEdge:
                batches[kind.rawValue] = .missingEdge(try detector.missingEdges(db, limit: limit))
            
            case .nearDuplicate:
                batches[kind.rawValue] = .nearDuplicate(try detector.nearDuplicates(db, limit: limit))
            }
        }
        
        return batches
    }
    
    public func integrate() async throws -> IntegrateResult {
        try await storage.write { db in
            var result = try integrate(db)
            let integrity = try corpus.checkFilesPresent(db, brain)
            result.integrityL1 = IntegrateResult.IntegrityReport(
                checked: integrity.checked,
                issues: integrity.issues
            )
            result.summary.integrityL1Issues = integrity.issues.count
            
            return result
        }
    }
    
    public func report() async throws -> ConsolidateTagReport {
        try await storage.run(FetchTagReportOperation())
    }
    
    // MARK: - Internal
    
    // Runs link learning, pruning, source verification, search index reconciliation and term validation. `integrityL1`
    // comes back empty here. The public `integrate()` fills it in.
    func integrate(_ db: StoreTransaction) throws -> IntegrateResult {
        let now = Int(Date().timeIntervalSince1970)
        let learner = LinkLearner(brain)
        
        try learner.learn(db, now: now)
        let linksPruned = try learner.removeForgotten(db, now: now)
        let windowsPruned = try learner.removePastWindows(db, now: now)
        
        let remindersPruned = try ActionReminder(brain).removePast(db, now: now)
        let tagSummary = try FetchTagReportOperation().execute(db)
        let sourceVerify = try SourceVerifier().verifyAll(db, brain)
        
        let prunedRippleFlags = try PruneResolvedRippleFlagsOperation(now: now).execute(db)
        
        _ = try PruneNoteEventsOperation(
            now: now,
            retentionDays: brain.config.getInt("lifecycle.retention_days", default: 180)
        ).execute(db)
        
        let searchIndex = try corpus.reconcileSearchIndex(db, brain)
        
        // Each term pass is best effort and runs in its own savepoint. A failure rolls back only that pass and is
        // reported by name in `degradedPasses`, so it cannot pass for having nothing to do.
        var degradedPasses: [String] = []
        
        func degrade(_ name: String, _ error: any Error) {
            degradedPasses.append("\(name): \(error)")
        }
        
        var validationPass = TermValidationPass()
        var staleRejected = 0
        
        let termValidator = TermValidator(keywords: keywords, tuning: enrichment)
        
        switch try db.savepoint({ try termValidator.validate(db) }) {
        case let .success(pass): validationPass = pass
        case let .failure(error): degrade("term_validation", error)
        }
        
        switch try db.savepoint({ try termValidator.rejectStale(db) }) {
        case let .success(rejected): staleRejected = rejected
        case let .failure(error): degrade("stale_rejection", error)
        }
        
        let termsActivated = validationPass.activated
        let termsRejected = validationPass.rejected + staleRejected
        
        let summary = IntegrateResult.Summary(
            remindersPruned: remindersPruned,
            rareTags: tagSummary.rare.count,
            resolvedRipplePruned: prunedRippleFlags,
            ftsRefilled: searchIndex.refilled,
            integrityL1Issues: 0,
            linksPruned: linksPruned,
            windowsPruned: windowsPruned,
            sourcesRechecked: sourceVerify.rechecked,
            sourcesBecameStale: sourceVerify.becameStale,
            sourcesRecovered: sourceVerify.recovered,
            sourcesMissing: sourceVerify.missing,
            sourcesUnreadable: sourceVerify.unreadable.count,
            termsActivated: termsActivated,
            termsRejected: termsRejected,
            degradedPasses: degradedPasses
        )
        
        return IntegrateResult(
            summary: summary,
            tagReport: tagSummary,
            integrityL1: IntegrateResult.IntegrityReport(checked: 0, issues: [])
        )
    }
    
    // MARK: - Private
}
