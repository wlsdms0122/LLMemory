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
        let outcome = try await storage.read { db in
            try related(
                db,
                text: text,
                kind: kind,
                sessionId: sessionId,
                includeBodies: includeBodies
            )
        }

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
        let outcome = try await storage.read { db in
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

        let hitIds = rows.map { row in row.id } + extra.map { note in note.id }
        let trimmedQuery = String(query.prefix(200))
        let payload: [String: JSONValue?] = [
            "query": .string(trimmedQuery),
            "stems": JSONValue(stems),
            "tags": JSONValue(tags),
            "limit": .integer(limit),
            "include_stale": .bool(includeStale),
            "exclude_tags": excludeTags.map { tags in JSONValue(tags) },
            "since_ts": sinceTs.map { timestamp in .integer(timestamp) },
            "hit_ids": JSONValue(rows.map { row in row.id }),
            "expand_ids": JSONValue(extra.map { note in note.id })
        ]
        let record = RetrievalRecord(
            sessionId: sessionId,
            activateIds: hitIds,
            payload: EventPayload(command: .search, payload)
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
                stemsBefore: stemsAskedBefore(db, stems: stems, sessionId: sessionId, at: now)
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
            payload: EventPayload(command: .related, [
                "text": .string(String(text.prefix(200))),
                "stems": JSONValue(stems),
                "hit_ids": JSONValue(snapshot.similar.map { note in note.id }),
                "expand_ids": JSONValue(snapshot.linked.map { note in note.id })
            ])
        )

        return (RelatedResult(snapshot: snapshot, bodies: bodies), record)
    }

    func neighbors(
        _ db: StoreTransaction,
        id: String,
        k: Int,
        sessionId: SessionId? = nil
    ) throws -> (scores: [NeighborScore], record: RetrievalRecord?) {
        let scores = try NeighborFinder(keywords: keywords, tuning: tuning, layout: brain.layout)
            .neighbors(db, of: id, limit: k)
        let record: RetrievalRecord? = scores.isEmpty ? nil : .init(
            sessionId: sessionId,
            payload: EventPayload(command: .neighbors, [
                "anchor": .string(id),
                "hit_ids": JSONValue(scores.map { score in score.id })
            ])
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
            try RetrievalRecorder(learner: LinkLearner(brain), ledger: ReadingLedger(brain)).record(db, record)
        }
    }

    // MARK: - Private
    private func stemsAskedBefore(
        _ db: StoreTransaction,
        stems: [String],
        sessionId: SessionId?,
        at now: Int
    ) throws -> [String] {
        try RetrievalLog().stemsAskedBefore(
            db,
            stems: stems,
            sessionId: sessionId,
            windowSec: tuning.primingWindowSec,
            at: now
        )
    }
}
