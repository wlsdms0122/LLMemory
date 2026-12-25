//
//  RetrievalLog.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// The record of retrievals (LLMEMORY-9).
struct RetrievalLog: Sendable {
    // MARK: - Property
    private let windows: ActivityWindowTracker
    private let retentionSec: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        let tuning = ActivationTuning(brain)
        
        windows = ActivityWindowTracker(windowGapSec: tuning.windowGapSec)
        retentionSec = tuning.retentionSec
    }
    
    // MARK: - Public
    func append(_ db: StoreTransaction, _ record: RetrievalRecord, at now: Int) throws {
        let request = record.request
        let retrievalId = try InsertRetrievalOperation(
            windowId: windows.window(db, at: now, label: record.sessionId?.rawValue),
            at: now,
            kind: request.kind.rawValue,
            text: request.text,
            isExpression: request.isExpression,
            conditions: request.conditionsJSON,
            form: request.form?.rawValue,
            parts: request.partsJSON
        )
            .execute(db)
        
        for note in record.notes {
            try InsertRetrievalNoteOperation(retrievalId: retrievalId, role: note.role, noteId: note.id, words: note.words)
                .execute(db)
        }
    }
    
    /// What was retrieved at `time` or later, in the order it was made. What is past is left out, removed or not.
    func retrievals(_ db: StoreTransaction, from time: Int, at now: Int) throws -> [Retrieval] {
        try FetchRetrievalsOperation(endedFrom: now - retentionSec, since: time).execute(db).compactMap(Retrieval.init)
    }
    
    /// The latest texts that can be asked again, newest first.
    func queries(_ db: StoreTransaction, limit: Int, at now: Int) throws -> [LoggedQuery] {
        try FetchRetrievalsOperation(
            endedFrom: now - retentionSec,
            kinds: [RetrievalKind.search, .related].map(\.rawValue),
            latest: limit
        )
            .execute(db)
            .reversed()
            .compactMap(LoggedQuery.init)
    }
    
    /// The stems of the query a session asked last before one that looks for `stems` (LLMEMORY-7). One that looked for
    /// nothing, or for the same, is passed over. `retrievalId` is that of the query itself when it is in the record.
    func stemsAskedBefore(
        _ db: StoreTransaction,
        stems: [String],
        sessionId: SessionId?,
        searcher: NoteSearcher,
        at now: Int,
        retrievalId: Int? = nil
    ) throws -> [String] {
        guard let sessionId else { return [] }
        
        // By their bytes, since strings compare equal across normalization forms and the index does not.
        let own = Set(stems.map { stem in Array(stem.utf8) })
        
        return try FetchAskedTextsOperation(
            label: sessionId.rawValue,
            since: now - searcher.tuning.primingWindowSec,
            beforeId: retrievalId
        )
            .execute(db)
            .lazy
            .map(searcher.stems)
            .first { asked in !asked.isEmpty && Set(asked.map { stem in Array(stem.utf8) }) != own } ?? []
    }
    
    // MARK: - Private
}
