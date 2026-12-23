//
//  ActionReminder.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Brings to mind the notes that govern what a caller is doing, which the caller did not ask for (LLMEMORY-4).
struct ActionReminder: Sendable {
    // MARK: - Property
    let brain: BrainContext
    
    /// How long a session is taken to have a note in mind after opening it or being given it.
    private var holdSec: Int { ActivationTuning(brain).windowGapSec }
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        self.brain = brain
    }
    
    // MARK: - Public
    /// Gives the notes that are due, and records that they were given.
    func remind(
        _ db: StoreTransaction,
        of actions: [String],
        sessionId: SessionId?,
        now: Int
    ) throws -> [GoverningNote] {
        let notes = try notesDue(db, for: actions, sessionId: sessionId, now: now)
        
        try record(db, notes, for: actions, sessionId: sessionId, now: now)
        
        return notes
    }
    
    /// The notes that govern any of the actions, less those the session has in mind.
    func notesDue(
        _ db: StoreTransaction,
        for actions: [String],
        sessionId: SessionId?,
        now: Int
    ) throws -> [GoverningNote] {
        let notes = try FetchGoverningNotesOperation(actions: actions).execute(db)
        
        guard let sessionId, !notes.isEmpty else { return notes }
        
        let held = try heldNoteIds(db, sessionId: sessionId, since: now - holdSec)
        
        return notes.filter { note in !held.contains(note.id) }
    }
    
    /// Records that the notes were given. It is an event of its own kind, so it is no part of an activity window.
    func record(
        _ db: StoreTransaction,
        _ notes: [GoverningNote],
        for actions: [String],
        sessionId: SessionId?,
        now: Int
    ) throws {
        guard !notes.isEmpty else { return }
        
        try RecordEventOperation(
            kind: .reminder,
            payload: ReminderEvent(actions: actions, noteIds: notes.map(\.id)).payload.json,
            sessionId: sessionId?.rawValue,
            ts: now
        )
            .execute(db)
    }
    
    // MARK: - Private
    private func heldNoteIds(_ db: StoreTransaction, sessionId: SessionId, since: Int) throws -> Set<String> {
        let opened = try FetchEventsOperation(kind: .retrieval, since: since, sessionId: sessionId.rawValue)
            .execute(db)
            .compactMap(RetrievalEvent.init)
            .filter { event in event.command == RetrievalCommand.get.rawValue }
            .flatMap(\.hitIds)
        let given = try FetchEventsOperation(kind: .reminder, since: since, sessionId: sessionId.rawValue)
            .execute(db)
            .compactMap(ReminderEvent.init)
            .flatMap(\.noteIds)
        
        return Set(opened + given)
    }
}
