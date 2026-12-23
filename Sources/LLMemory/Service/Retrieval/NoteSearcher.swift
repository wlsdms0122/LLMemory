//
//  NoteSearcher.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Full-text search. A question that came before has a part in the order and none in what matches (LLMEMORY-7).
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
    /// Finds notes by free text, or by the caller's own FTS5 expression when it is `raw`. `stemsBefore` are what the
    /// question before looked for.
    func search(
        _ db: StoreTransaction,
        query: String,
        raw: Bool = false,
        stemsBefore: [String] = [],
        tags: [String] = [],
        excludeTags: [String] = [],
        sinceTs: Int? = nil,
        includeStale: Bool = false,
        limit: Int = 5
    ) throws -> [SearchRow] {
        try SearchNotesFTSOperation(
            match: raw ? .raw(query) : .prefixes(stems(in: query)),
            boost: stemsBefore.isEmpty ? nil : FTSBoost(match: .prefixes(stemsBefore), weight: tuning.primingWeight),
            tags: tags,
            excludeTags: excludeTags,
            sinceTs: sinceTs,
            includeStale: includeStale,
            limit: limit
        )
            .execute(db)
    }
    
    func cues(in text: String) -> [String] {
        keywords.keywords(in: text, limit: RetrievalCue.limit)
    }
    
    func stems(in text: String) -> [String] {
        stemmer.stems(of: cues(in: text))
    }
    
    // MARK: - Private
}
