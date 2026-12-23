//
//  ReadingLedger.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation

/// What openings gave back of each note, fading as the evidence for a link does (LLMEMORY-8).
struct ReadingLedger: Sendable {
    // MARK: - Property
    let decay: ExponentialDecay
    
    // MARK: - Initializer
    init(decay: ExponentialDecay) {
        self.decay = decay
    }
    
    init(_ brain: BrainContext) {
        self.init(decay: ExponentialDecay(halfLifeDays: LinkPlasticity(brain.genes).halfLifeDays))
    }
    
    // MARK: - Public
    /// The costs of the notes there are, the greatest first.
    func costs(_ db: StoreTransaction, at now: Int) throws -> [ReadingCost] {
        try FetchReadingCostsOperation().execute(db)
            .map { row in cost(row, at: now) }
            .sorted { lhs, rhs in
                lhs.words != rhs.words
                    ? lhs.words > rhs.words
                    : lhs.noteId.unicodeScalars.lexicographicallyPrecedes(rhs.noteId.unicodeScalars)
            }
    }
    
    /// Counts one opening of a note. One that gave no words is not counted.
    func add(_ db: StoreTransaction, _ noteId: String, words: Int, at now: Int) throws {
        guard words > 0 else { return }
        
        try add(db, ReadingCost(noteId: noteId, words: Double(words), openings: 1), to: noteId, at: now)
    }
    
    /// Gives what a note cost to the note it was merged into.
    func redirect(_ db: StoreTransaction, from noteId: String, into targetId: String, at now: Int) throws {
        try divide(db, of: noteId, among: [targetId], at: now)
    }
    
    /// Divides what a note cost equally among the notes that hold its text now.
    func divide(_ db: StoreTransaction, of noteId: String, among noteIds: [String], at now: Int) throws {
        guard let row = try FetchReadingCostsOperation(noteId: noteId, includesAway: true).execute(db).first else { return }
        
        let whole = cost(row, at: now)
        let share = 1 / Double(noteIds.count)
        
        try DeleteReadingCostOperation(noteId: noteId).execute(db)
        
        for target in noteIds {
            try add(
                db,
                ReadingCost(noteId: noteId, words: whole.words * share, openings: whole.openings * share),
                to: target,
                at: now
            )
        }
    }
    
    /// Works every cost out at `now` and stores it as set then, so that what has passed keeps the half-life it passed
    /// under when that is about to change.
    func settle(_ db: StoreTransaction, at now: Int) throws {
        for row in try FetchReadingCostsOperation(includesAway: true).execute(db) where row.setAt < now {
            let cost = cost(row, at: now)
            
            try UpsertReadingCostOperation(
                ReadingCostRow(noteId: row.noteId, words: cost.words, openings: cost.openings, setAt: now)
            )
                .execute(db)
        }
    }
    
    // MARK: - Private
    private func add(_ db: StoreTransaction, _ gain: ReadingCost, to noteId: String, at now: Int) throws {
        let row = try FetchReadingCostsOperation(noteId: noteId, includesAway: true).execute(db).first
        let latest = max(now, row?.setAt ?? now)
        let current = row.map { row in cost(row, at: latest) }
        
        try UpsertReadingCostOperation(
            ReadingCostRow(
                noteId: noteId,
                words: (current?.words ?? 0) + decay.remaining(of: gain.words, after: latest - now),
                openings: (current?.openings ?? 0) + decay.remaining(of: gain.openings, after: latest - now),
                setAt: latest
            )
        )
            .execute(db)
    }
    
    private func cost(_ row: ReadingCostRow, at now: Int) -> ReadingCost {
        ReadingCost(
            noteId: row.noteId,
            words: decay.remaining(of: row.words, after: now - row.setAt),
            openings: decay.remaining(of: row.openings, after: now - row.setAt)
        )
    }
}
