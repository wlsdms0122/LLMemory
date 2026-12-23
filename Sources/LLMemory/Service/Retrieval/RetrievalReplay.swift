//
//  RetrievalReplay.swift
//  LLMemory
//
//  Created by JSilver on 10/12/26.
//

import Foundation

// Re-runs the logged retrieval queries under two sets of numbers and reports
// where the two rankings part.
//
// It holds the tunings rather than a brain to read them from, because a replay
// has to be able to say which numbers it ran with, and one that re-derived
// them mid-flight could not. Which brain, and which gene, produced them is the
// caller's business.
//
// It takes a transaction rather than opening one: the two passes have to see
// the same corpus, and whoever wants a replay already has a reason to be
// reading.
struct RetrievalReplay {
    // MARK: - Property
    private let baseline: RetrievalTuning
    private let candidate: RetrievalTuning
    private let keywords: any KeywordExtracting
    private let entities: any EntityHinting

    // MARK: - Initializer
    init(
        baseline: RetrievalTuning,
        candidate: RetrievalTuning,
        keywords: any KeywordExtracting,
        entities: any EntityHinting
    ) {
        self.baseline = baseline
        self.candidate = candidate
        self.keywords = keywords
        self.entities = entities
    }

    // MARK: - Public
    func run(
        _ db: StoreTransaction,
        limit: Int,
        sampleDivergences: Int
    ) throws -> RetrievalReplayResult {
        let logged = try FetchLoggedRetrievalQueriesOperation(limit: limit).execute(db)

        var divergences: [RetrievalDivergence] = []
        var changed = 0

        for query in logged {
            let baselineIds = try rank(db, query, tuning: baseline)
            let candidateIds = try rank(db, query, tuning: candidate)

            guard baselineIds != candidateIds else { continue }

            changed += 1

            if divergences.count < sampleDivergences {
                divergences.append(
                    RetrievalDivergence(
                        query: "\(query.replay.command.rawValue): \(query.text)",
                        baseline: baselineIds,
                        candidate: candidateIds
                    )
                )
            }
        }

        return RetrievalReplayResult(
            replayed: logged.count,
            changed: changed,
            divergences: divergences
        )
    }

    // MARK: - Private
    private func rank(
        _ db: StoreTransaction,
        _ query: FetchLoggedRetrievalQueriesOperation.LoggedQuery,
        tuning: RetrievalTuning
    ) throws -> [String] {
        switch query.replay {
        case let .search(tags, limit):
            return try SearchNotesFTSOperation(
                match: .text(query.text, keywords: keywords),
                tags: tags,
                limit: limit,
                sessionId: query.sessionId,
                primingWindowMin: tuning.primingWindowMin,
                primingAlpha: tuning.primingAlpha
            ).execute(db)
                .map { hit in hit.id }

        case .related:
            let snapshot = try BuildFramingSnapshotOperation(
                text: query.text,
                sessionId: query.sessionId,
                keywords: keywords,
                entities: entities,
                similarLimit: tuning.similarLimit,
                expandHops: tuning.expandHops,
                neighborFloor: tuning.neighborFloor,
                siblingDiscount: tuning.siblingDiscount,
                primingWindowMin: tuning.primingWindowMin,
                primingAlpha: tuning.primingAlpha
            ).execute(db)

            return snapshot.similar.map { note in note.id }
                + snapshot.linked.map { note in note.id }
                + snapshot.vectorLinked.map { note in note.id }
        }
    }
}
