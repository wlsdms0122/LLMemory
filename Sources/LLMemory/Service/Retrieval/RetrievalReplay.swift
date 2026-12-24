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
        let logged = try RetrievalLog().queries(db, limit: limit)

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
        _ query: LoggedQuery,
        tuning: RetrievalTuning
    ) throws -> [String] {
        let searcher = NoteSearcher(keywords: keywords, tuning: tuning)
        let stemsBefore = try RetrievalLog().stemsAskedBefore(
            db,
            stems: searcher.stems(in: query.text),
            sessionId: query.sessionId,
            windowSec: tuning.primingWindowSec,
            at: query.ts,
            eventId: query.id
        )

        switch query.replay {
        case let .search(tags, limit):
            return try searcher
                .search(db, query: query.text, stemsBefore: stemsBefore, tags: tags, limit: limit)
                .map(\.id)

        case .related:
            let snapshot = try FramingBuilder(keywords: keywords, entities: entities, tuning: tuning)
                .snapshot(db, text: query.text, stemsBefore: stemsBefore)

            return snapshot.similar.map(\.id) + snapshot.linked.map(\.id) + snapshot.vectorLinked.map(\.id)
        }
    }
}
