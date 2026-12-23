//
//  NoteSearcher.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Full-text search, reordered by what the session has been reading.
struct NoteSearcher: Sendable {
    // MARK: - Property
    let keywords: any KeywordExtracting
    let tuning: RetrievalTuning
    
    private let stemmer = WordStemmer()
    
    // MARK: - Initializer
    init(keywords: any KeywordExtracting, tuning: RetrievalTuning) {
        self.keywords = keywords
        self.tuning = tuning
    }
    
    // MARK: - Public
    /// Finds notes by free text, or by the caller's own FTS5 expression when it is `raw`.
    func search(
        _ db: StoreTransaction,
        query: String,
        raw: Bool = false,
        tags: [String] = [],
        excludeTags: [String] = [],
        sinceTs: Int? = nil,
        includeStale: Bool = false,
        limit: Int = 5,
        sessionId: SessionId? = nil
    ) throws -> [SearchRow] {
        let match = raw ? FTSMatch.raw(query) : .prefixes(stemmer.stems(of: cues(in: query)))
        let prior = prior(db, sessionId: sessionId)
        let pool = try SearchNotesFTSOperation(
            match: match,
            tags: tags,
            excludeTags: excludeTags,
            sinceTs: sinceTs,
            includeStale: includeStale,
            limit: prior.poolSize(limit: limit)
        )
            .execute(db)
        
        return prior.rerank(pool, alpha: tuning.primingAlpha, limit: limit)
    }
    
    func cues(in text: String) -> [String] {
        keywords.keywords(in: text, limit: RetrievalCue.limit)
    }
    
    // MARK: - Private
    /// A prior that cannot be read is no reason to refuse the query it would have reordered.
    private func prior(_ db: StoreTransaction, sessionId: SessionId?) -> TagPrior {
        guard let sessionId else { return .none }
        
        return (try? TagPrior(
            db,
            sessionId: sessionId,
            windowSec: tuning.primingWindowMin * 60,
            now: Int(Date().timeIntervalSince1970)
        )) ?? .none
    }
}
