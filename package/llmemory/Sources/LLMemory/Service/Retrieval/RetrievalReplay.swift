//
//  RetrievalReplay.swift
//  LLMemory
//
//  Created by JSilver on 10/12/26.
//

import Foundation

/// Re-runs logged retrieval queries under two tunings and reports where the result ids differ. Only `related` queries
/// receive the tuning. The tunings are passed in so a replay can say which numbers it ran with, so do not re-derive
/// them mid-run. `run` takes the caller's transaction so that both passes see the same corpus.
struct RetrievalReplay {
    // MARK: - Property
    private let log: RetrievalLog
    private let baseline: RetrievalTuning
    private let candidate: RetrievalTuning
    private let keywords: any KeywordExtracting
    private let entities: any EntityHinting
    
    // MARK: - Initializer
    init(
        log: RetrievalLog,
        baseline: RetrievalTuning,
        candidate: RetrievalTuning,
        keywords: any KeywordExtracting,
        entities: any EntityHinting
    ) {
        self.log = log
        self.baseline = baseline
        self.candidate = candidate
        self.keywords = keywords
        self.entities = entities
    }
    
    // MARK: - Public
    func run(
        _ db: StoreTransaction,
        limit: Int,
        sampleDivergences: Int,
        at now: Int
    ) throws -> RetrievalReplayResult {
        let logged = try log.queries(db, limit: limit, at: now)
        
        var divergences: [RetrievalDivergence] = []
        var changed = 0
        
        for query in logged {
            let baselineIds = try rank(db, query, tuning: baseline, at: now)
            let candidateIds = try rank(db, query, tuning: candidate, at: now)
            
            guard baselineIds != candidateIds else { continue }
            
            changed += 1
            
            if divergences.count < sampleDivergences {
                divergences.append(
                    RetrievalDivergence(
                        query: "\(query.request.kind.rawValue): \(query.text)",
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
        tuning: RetrievalTuning,
        at now: Int
    ) throws -> [String] {
        let conditions = query.request.conditions
        
        switch query.request.kind {
        case .search:
            return try NoteSearcher(keywords: keywords)
                .search(
                    db,
                    query: query.text,
                    raw: query.request.isExpression == true,
                    tags: conditions?.tags ?? [],
                    excludeTags: conditions?.excludeTags ?? [],
                    includeStale: conditions?.includeStale ?? false,
                    limit: conditions?.limit ?? 5
                )
                .map(\.id)
        
        case .related:
            let snapshot = try FramingBuilder(keywords: keywords, entities: entities, tuning: tuning)
                .snapshot(
                    db,
                    text: query.text,
                    kind: conditions?.kind.flatMap(LinkKind.init),
                    at: now
                )
            
            return snapshot.similar.map(\.id) + snapshot.linked.map(\.id)
        
        case .neighbors, .read:
            return []
        }
    }
}
