//
//  RetrievalService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Retrieval-domain service — the associative surfaces (search, related,
// neighbors, entity) and the side-effect record they derive. Reads run in a
// read scope; the record is applied afterwards in its own write scope, so
// retrieval must not fail because its trace could not be written.
public struct RetrievalService: RetrievalServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let keywords: any KeywordExtracting
    let entities: any EntityHinting
    let recordsUse: Bool

    // How far this brain's genes say retrieval reaches. Named in one place;
    // the operations take the numbers.
    var tuning: RetrievalTuning { RetrievalTuning(brain.genes) }

    // MARK: - Initializer
    init(
        storage: any StoreAccessible,
        brain: BrainContext,
        keywords: any KeywordExtracting,
        entities: any EntityHinting,
        recordsUse: Bool = true
    ) {
        self.storage = storage
        self.brain = brain
        self.keywords = keywords
        self.entities = entities
        self.recordsUse = recordsUse
    }

    // MARK: - Public
    public func search(
        query: String,
        tags: [String],
        limit: Int,
        expand: Int,
        sessionId: SessionId?,
        includeStale: Bool,
        excludeTags: [String],
        raw: Bool
    ) async throws -> (rows: [SearchRow], extra: [ExpandedNote]) {
        let outcome = try await storage.read { db in
            try search(
                db,
                query: query,
                tags: tags,
                limit: limit,
                expand: expand,
                sessionId: sessionId,
                includeStale: includeStale,
                excludeTags: excludeTags.isEmpty ? nil : excludeTags,
                raw: raw
            )
        }

        try await applyRecord(outcome.record)

        return (outcome.rows, outcome.extra)
    }

    public func related(
        text: String,
        kind: LinkKind?,
        sessionId: SessionId?,
        includeBodies: Bool
    ) async throws -> RelatedResult {
        let read: @Sendable (StoreTransaction) throws -> (result: RelatedResult, record: RetrievalRecord) = { db in
            try related(
                db,
                text: text,
                kind: kind,
                sessionId: sessionId,
                includeBodies: includeBodies
            )
        }
        let outcome = includeBodies ? try await storage.readNotes(read) : try await storage.read(read)

        let degraded = try await applyRecord(outcome.record)

        guard !degraded.isEmpty else { return outcome.result }

        var snapshot = outcome.result.snapshot
        snapshot.degraded.append(contentsOf: degraded)

        return RelatedResult(snapshot: snapshot, bodies: outcome.result.bodies)
    }

    public func neighbors(
        id: String,
        k: Int,
        sessionId: SessionId?
    ) async throws -> [NeighborScore] {
        let outcome = try await storage.readNotes { db in
            try neighbors(db, id: id, k: k, sessionId: sessionId)
        }

        try await applyRecord(outcome.record)

        return outcome.scores
    }

    public func entity(
        name: String?,
        limit: Int
    ) async throws -> [EntityHit] {
        try await storage.read { db in
            try LookupEntitiesOperation(name: name, limit: limit).execute(db)
        }
    }

    /// What was retrieved at `time` or later. Asking for it leaves nothing in the record.
    public func retrievals(from time: Date) async throws -> [Retrieval] {
        let time = Int(time.timeIntervalSince1970.rounded(.down))
        let now = Int(Date().timeIntervalSince1970)
        
        return try await storage.read { db in try RetrievalLog(brain).retrievals(db, from: time, at: now) }
    }

    // MARK: - Internal
    func search(
        _ db: StoreTransaction,
        query: String,
        tags: [String] = [],
        limit: Int = 5,
        expand: Int = 0,
        sessionId: SessionId? = nil,
        includeStale: Bool = false,
        excludeTags: [String]? = nil,
        sinceTs: Int? = nil,
        raw: Bool = false,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> (rows: [SearchRow], extra: [ExpandedNote], record: RetrievalRecord) {
        let searcher = NoteSearcher(keywords: keywords, tuning: tuning)
        let stems = raw ? [] : searcher.stems(in: query)
        let rows = try searcher.search(
            db,
            query: query,
            raw: raw,
            stemsBefore: raw ? [] : try stemsAskedBefore(db, stems: stems, sessionId: sessionId, at: now),
            tags: tags,
            excludeTags: excludeTags ?? [],
            sinceTs: sinceTs,
            includeStale: includeStale,
            limit: limit
        )
        let extra = expand > 0
            ? (try? LinkExpander(plasticity: tuning.plasticity, siblingDiscount: tuning.siblingDiscount)
                .expand(db, from: rows.map(\.id), limit: expand, at: now)) ?? []
            : []

        let notes = rows.map { row in RetrievedNote(row.id, .matched) } + extra.map { note in RetrievedNote(note.id, .linked) }
        let conditions = RetrievalConditions(
            limit: limit,
            expand: max(expand, 0),
            tags: tags,
            excludeTags: excludeTags ?? [],
            includeStale: includeStale
        )
        let record = RetrievalRecord(
            sessionId: sessionId,
            activateIds: notes.map(\.id),
            request: .search(query, isExpression: raw, conditions),
            notes: notes
        )

        return (rows, extra, record)
    }

    func related(
        _ db: StoreTransaction,
        text: String,
        kind: LinkKind?,
        sessionId: SessionId?,
        includeBodies: Bool,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> (result: RelatedResult, record: RetrievalRecord) {
        let stems = NoteSearcher(keywords: keywords, tuning: tuning).stems(in: text)
        let snapshot = try FramingBuilder(keywords: keywords, entities: entities, tuning: tuning)
            .snapshot(
                db,
                text: text,
                kind: kind,
                stemsBefore: stemsAskedBefore(db, stems: stems, sessionId: sessionId, at: now),
                at: now
            )

        var bodies: [String: String] = [:]

        if includeBodies {
            for note in snapshot.similar {
                let path = brain.layout.file(forId: note.id)

                if let body = try? String(contentsOf: path, encoding: .utf8) {
                    bodies[note.id] = body
                }
            }
        }

        let record = RetrievalRecord(
            sessionId: sessionId,
            request: .related(text, kind: kind),
            notes: snapshot.similar.map { note in RetrievedNote(note.id, .matched) }
                + snapshot.linked.map { note in RetrievedNote(note.id, .linked) }
                + snapshot.vectorLinked.map { note in RetrievedNote(note.id, .vector) }
        )

        return (RelatedResult(snapshot: snapshot, bodies: bodies), record)
    }

    func neighbors(
        _ db: StoreTransaction,
        id: String,
        k: Int,
        sessionId: SessionId? = nil,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> (scores: [NeighborScore], record: RetrievalRecord) {
        let scores = try NeighborFinder(keywords: keywords, tuning: tuning, layout: brain.layout)
            .neighbors(db, of: id, limit: k, at: now)
        let record = RetrievalRecord(
            sessionId: sessionId,
            request: .neighbors(limit: k),
            notes: [RetrievedNote(id, .anchor)] + scores.map { score in RetrievedNote(score.id, .neighbor) }
        )

        return (scores, record)
    }

    // The one place read-derived side effects get applied — surfaces never
    // juggle the record by hand. Throws when the mandatory state transition
    // (activation) fails; advisory failures come back as degraded notes.
    @discardableResult
    func applyRecord(
        _ record: RetrievalRecord?
    ) async throws -> [String] {
        guard recordsUse, let record else { return [] }

        return try await storage.write { db in
            try RetrievalRecorder(brain).record(db, record)
        }
    }

    // MARK: - Private
    private func stemsAskedBefore(
        _ db: StoreTransaction,
        stems: [String],
        sessionId: SessionId?,
        at now: Int
    ) throws -> [String] {
        try RetrievalLog(brain).stemsAskedBefore(
            db,
            stems: stems,
            sessionId: sessionId,
            searcher: NoteSearcher(keywords: keywords, tuning: tuning),
            at: now
        )
    }
}
