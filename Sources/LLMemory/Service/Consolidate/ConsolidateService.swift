//
//  ConsolidateService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Consolidation-domain service — the periodic hygiene passes.
public struct ConsolidateService: ConsolidateServiceable {
    // MARK: - Property
    // Candidate-kind catalog — code-owned vocabulary for the surfacing CLI.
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
        // The string→Kind conversion happens once, at the API boundary — an
        // unknown kind is a caller bug, not an empty result.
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

    // The detector dispatch — one batch per requested kind; the closed enum
    // makes the switch exhaustive, so a new kind cannot be forgotten here.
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

            case .enrichReview:
                batches[kind.rawValue] = .flagged(try detector.enrichReviewCandidates(db, limit: limit))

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

    // A: non-destructive integration — succession, retention compaction,
    // hygiene prunes, term validation, disagreement review, vector rebuild.
    func integrate(_ db: StoreTransaction) throws -> IntegrateResult {
        let now = Int(Date().timeIntervalSince1970)
        let retentionSec = brain.config.getInt("events.retention_days", default: 30) * 24 * 60 * 60

        let learner = LinkLearner(brain)
        
        try learner.learn(db, now: now)
        let linksPruned = try learner.removeForgotten(db, now: now)
        let windowsPruned = try learner.removeLearnedWindows(db, now: now)

        let eventsCompacted = try CompactOldEventsOperation(now: now, retentionSec: retentionSec).execute(db).compacted
        let tagSummary = try FetchTagReportOperation().execute(db)
        let sourceVerify = try SourceVerifier().verifyAll(db, brain)

        let prunedTags = try PruneUnusedVocabTagsOperation().execute(db)
        let prunedRippleFlags = try PruneResolvedRippleFlagsOperation(now: now).execute(db)

        _ = try PruneOldLifecycleEventsOperation(
            now: now,
            retentionDays: brain.config.getInt("lifecycle.retention_days", default: 180)
        ).execute(db)

        let ftsPrune = try corpus.reconcileSearchIndex(db, brain)

        // Best-effort passes run as savepointed attempts — a failure rolls
        // its own statements back and is reported by name instead of being
        // silently indistinguishable from "nothing to do".
        var degradedPasses: [String] = []

        func degrade(_ name: String, _ error: any Error) {
            degradedPasses.append("\(name): \(error)")
        }

        var validationPass = TermValidationPass()
        var staleRejected = 0
        var reviewPass = EnrichmentReviewPass()

        let termValidator = TermValidator(keywords: keywords, tuning: enrichment)

        switch try db.savepoint({ try termValidator.validate(db) }) {
        case .success(let pass): validationPass = pass
        case .failure(let error): degrade("term_validation", error)
        }

        switch try db.savepoint({ try termValidator.rejectStale(db) }) {
        case .success(let rejected): staleRejected = rejected
        case .failure(let error): degrade("stale_rejection", error)
        }

        let assocLinks = try LinkReader(plasticity: plasticity).links(db, kind: .assoc, at: now).map(\.link)
        let reviewer = DisagreementReviewer(floor: enrichment.disagreeFloor)

        switch try db.savepoint({ try reviewer.review(assocLinks, db, now: now) }) {
        case .success(let pass): reviewPass = pass
        case .failure(let error): degrade("enrich_review", error)
        }

        let termsActivated = validationPass.activated
        let termsRejected = validationPass.rejected + staleRejected

        var vectorBuild: VectorBuildResult?

        switch try db.savepoint({ try VectorIndexer(dimension: enrichment.vectorDimension, plasticity: plasticity).build(db) }) {
        case .success(let build): vectorBuild = build
        case .failure(let error): degrade("vector_build", error)
        }
        let summary = IntegrateResult.Summary(
            eventsCompacted: eventsCompacted,
            rareTags: tagSummary.rare.count,
            unusedVocabTags: tagSummary.unused.count,
            unusedVocabPruned: prunedTags.count,
            resolvedRipplePruned: prunedRippleFlags,
            ftsOrphansPruned: ftsPrune.orphansPruned,
            ftsRefilled: ftsPrune.refilled,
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
            enrichReviewFlagged: reviewPass.flagged,
            enrichReviewResolved: reviewPass.resolved,
            vectorsBuilt: (vectorBuild?.skipped == false) ? (vectorBuild?.noteCount ?? 0) : 0,
            degradedPasses: degradedPasses
        )
        var tracePayload: [String: JSONValue?] = [
            "action": "integrate",
            "events_compacted": .integer(eventsCompacted)
        ]

        // The summary is already a Codable shape, so it arrives as payload
        // values rather than as Any that has to be re-inspected on the way in.
        if let data = try? JSONEncoder().encode(summary),
            let decoded = try? JSONDecoder().decode([String: JSONValue].self, from: data) {
            for (key, value) in decoded { tracePayload[key] = value }
        }

        try? RecordEventOperation(kind: .consolidation, payload: EventPayload(tracePayload).json, ts: now).execute(db)

        return IntegrateResult(
            summary: summary,
            tagReport: tagSummary,
            prune: IntegrateResult.PruneReport(
                tagVocab: .init(pruned: prunedTags, count: prunedTags.count)
            ),
            integrityL1: IntegrateResult.IntegrityReport(checked: 0, issues: [])
        )
    }

    // MARK: - Private
}
