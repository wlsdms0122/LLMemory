//
//  FramingBuilder.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Assembles what a piece of text brings to mind: the notes that match it, what those lead to through links and
/// vectors, and the tags and entities around them. An expansion that fails costs its own hits and is reported.
struct FramingBuilder: Sendable {
    // MARK: - Property
    private let searcher: NoteSearcher
    private let entities: any EntityHinting
    private let tuning: RetrievalTuning
    
    // MARK: - Initializer
    init(keywords: any KeywordExtracting, entities: any EntityHinting, tuning: RetrievalTuning) {
        searcher = NoteSearcher(keywords: keywords, tuning: tuning)
        self.entities = entities
        self.tuning = tuning
    }
    
    // MARK: - Public
    func snapshot(
        _ db: StoreTransaction,
        text: String,
        kind: LinkKind? = nil,
        stemsBefore: [String] = [],
        at now: Int
    ) throws -> FramingSnapshot {
        let hints = entities.hints(in: text)
        let similar = try searcher.search(db, query: text, stemsBefore: stemsBefore, limit: tuning.similarLimit)
            .map(SimilarNote.init)
        let similarIds = similar.map(\.id)
        var degraded: [String] = []
        
        func attempt<T>(_ name: String, _ body: () throws -> [T]) -> [T] {
            do {
                return try body()
            } catch {
                degraded.append("\(name): \(error)")
                return []
            }
        }
        
        let linked = attempt("linked") {
            try LinkExpander(plasticity: tuning.plasticity, siblingDiscount: tuning.siblingDiscount)
                .expand(db, from: similarIds, hops: tuning.expandHops, kind: kind, at: now)
        }
        let vectorLinked = attempt("vector_linked") {
            try VectorExpander()
                .expand(db, from: similarIds, limit: tuning.similarLimit, excluding: Set(linked.map(\.id)))
        }
        
        return FramingSnapshot(
            keywords: searcher.cues(in: text),
            similar: similar,
            linked: linked,
            vectorLinked: vectorLinked,
            topTags: try FetchTopTagsOperation().execute(db),
            cooccur: try FetchTagCooccurrenceOperation(tags: Set(similar.flatMap(\.tags)).sorted()).execute(db),
            vocab: try FetchTagVocabOperation().execute(db),
            entityHints: hints,
            entityHits: try FetchEntityHitsOperation(entities: hints).execute(db),
            degraded: degraded
        )
    }
    
    // MARK: - Private
}
