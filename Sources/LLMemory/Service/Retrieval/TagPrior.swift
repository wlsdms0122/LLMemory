//
//  TagPrior.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What a session has been reading lately, as the share of its recent hits that carry each tag, and the reordering
/// that follows from it.
struct TagPrior: Sendable {
    // MARK: - Property
    static let none = TagPrior(weights: [:])
    
    let weights: [String: Double]
    
    // MARK: - Initializer
    init(_ db: StoreTransaction, sessionId: SessionId, windowSec: Int, now: Int) throws {
        let ids = try FetchEventsOperation(
            kind: .retrieval,
            since: now - windowSec,
            sessionId: sessionId.rawValue,
            latest: 50
        )
            .execute(db)
            .compactMap(RetrievalEvent.init)
            .flatMap(\.surfacedIds)
        let tagsByNote = try FetchTagsByNoteOperation(noteIds: Array(Set(ids))).execute(db)
        let tagged = ids.compactMap { id in tagsByNote[id] }
        let counts = tagged.joined().reduce(into: [String: Double]()) { counts, tag in counts[tag, default: 0] += 1 }
        
        // Divided by hits, not by tag occurrences: a tag on every hit is a full 1 however many tags those notes
        // carry, so the prior keeps one scale on a richly tagged corpus.
        weights = counts.mapValues { count in count / Double(tagged.count) }
    }
    
    init(weights: [String: Double]) {
        self.weights = weights
    }
    
    // MARK: - Public
    /// How many rows to fetch for an answer of `limit`. Reordering can only promote what was fetched.
    func poolSize(limit: Int) -> Int {
        weights.isEmpty ? limit : limit + min(limit * 2, 30)
    }
    
    /// Each row is raised by its warmest tag, not by the sum, so carrying many tags is no advantage by itself.
    func rerank(_ pool: [SearchRow], alpha: Double, limit: Int) -> [SearchRow] {
        guard !weights.isEmpty else { return Array(pool.prefix(limit)) }
        
        let count = Double(pool.count)
        let scored = pool.enumerated().map { index, row in
            let warmth = row.tags.compactMap { tag in weights[tag] }.max() ?? 0
            
            return (index: index, score: count - Double(index) + alpha * warmth * count, row: row)
        }
        
        return scored
            .sorted { lhs, rhs in lhs.score != rhs.score ? lhs.score > rhs.score : lhs.index < rhs.index }
            .prefix(limit)
            .map(\.row)
    }
    
    // MARK: - Private
}
