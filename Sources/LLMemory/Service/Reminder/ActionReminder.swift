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
    private var holdSeconds: Int { ActivationTuning(brain).windowGapSeconds }
    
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
        
        try record(db, notes, sessionId: sessionId, now: now)
        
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
        
        let held = try heldNoteIds(db, sessionId: sessionId, since: now - holdSeconds)
        
        return notes.filter { note in !held.contains(note.id) }
    }
    
    /// Records that the notes were given. Without a session there is none to hold them back from.
    func record(_ db: StoreTransaction, _ notes: [GoverningNote], sessionId: SessionId?, now: Int) throws {
        guard let sessionId else { return }
        
        try RecordRemindersOperation(noteIds: notes.map(\.id), label: sessionId.rawValue, now: now).execute(db)
    }
    
    /// Removes the reminders that hold nothing back, however long a session is taken to have a note in mind.
    func removePast(_ db: StoreTransaction, now: Int) throws -> Int {
        try PruneRemindersOperation(before: now - ActivationTuning.longestWindowGapSeconds).execute(db)
    }
    
    // MARK: - Private
    private func heldNoteIds(_ db: StoreTransaction, sessionId: SessionId, since: Int) throws -> Set<String> {
        let opened = try FetchOpenedNoteIdsOperation(label: sessionId.rawValue, since: since).execute(db)
        let given = try FetchRemindedNoteIdsOperation(label: sessionId.rawValue, since: since).execute(db)
        
        return opened.union(given)
    }
}
