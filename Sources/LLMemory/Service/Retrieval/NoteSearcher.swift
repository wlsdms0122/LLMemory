//
//  NoteSearcher.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Full-text search (LLMEMORY-3).
struct NoteSearcher: Sendable {
    // MARK: - Property
    let keywords: any KeywordExtracting
    
    private let stemmer = WordStemmer()
    
    // MARK: - Initializer
    init(keywords: any KeywordExtracting) {
        self.keywords = keywords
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
        limit: Int = 5
    ) throws -> [SearchRow] {
        try SearchNotesFTSOperation(
            match: raw ? .raw(query) : .prefixes(stems(in: query)),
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
