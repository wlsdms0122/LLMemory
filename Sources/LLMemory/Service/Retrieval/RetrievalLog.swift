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
    private let retentionSeconds: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        let tuning = ActivationTuning(brain)
        
        windows = ActivityWindowTracker(windowGapSeconds: tuning.windowGapSeconds)
        retentionSeconds = tuning.retentionSeconds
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
            conditions: try request.conditionsJSON,
            form: request.form?.rawValue,
            parts: try request.partsJSON
        )
            .execute(db)
        
        for note in record.notes {
            try InsertRetrievalNoteOperation(retrievalId: retrievalId, role: note.role, noteId: note.id, words: note.words)
                .execute(db)
        }
    }
    
    /// What was retrieved at `time` or later, in the order it was made. What is past is left out, removed or not.
    func retrievals(_ db: StoreTransaction, from time: Int, at now: Int) throws -> [Retrieval] {
        try FetchRetrievalsOperation(endedFrom: now - retentionSeconds, since: time).execute(db).compactMap(Retrieval.init)
    }
    
    /// The latest texts that can be asked again, newest first.
    func queries(_ db: StoreTransaction, limit: Int, at now: Int) throws -> [LoggedQuery] {
        try FetchRetrievalsOperation(
            endedFrom: now - retentionSeconds,
            kinds: [RetrievalKind.search, .related].map(\.rawValue),
            latest: limit
        )
            .execute(db)
            .reversed()
            .compactMap(LoggedQuery.init)
    }
    
    // MARK: - Private
}
