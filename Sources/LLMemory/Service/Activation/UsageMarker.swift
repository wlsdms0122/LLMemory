//
//  UsageMarker.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Records that a surfaced note was used. A mark needs a hit to land on, so only what was observed can be marked.
struct UsageMarker: Sendable {
    // MARK: - Property
    /// The share of a note's words a response has to repeat to count as having used it.
    private static let overlapFloor = 0.3
    
    let lookbackSec: Int
    
    // MARK: - Initializer
    // MARK: - Public
    /// Which of the notes surfaced within the lookback, in a derived hit or in an event no window has taken yet.
    func surfaced(
        _ db: StoreTransaction,
        among noteIds: [String],
        sessionId: SessionId?,
        now: Int
    ) throws -> Set<String> {
        let wanted = Set(noteIds)
        let since = now - lookbackSec
        let hits = try FetchHitNoteIdsOperation(
            noteIds: noteIds,
            since: since,
            label: sessionId?.rawValue
        )
            .execute(db)
        
        guard !hits.isSuperset(of: wanted) else { return hits }
        
        let events = try FetchEventsOperation(kind: .retrieval, since: since, sessionId: sessionId?.rawValue).execute(db)
        
        return hits.union(events.compactMap(RetrievalEvent.init).flatMap(\.surfacedIds).filter(wanted.contains))
    }
    
    /// Marks each note's last hit. With a response the note has to show up in it; without one the caller's word is
    /// what is recorded.
    func mark(
        _ db: StoreTransaction,
        noteIds: [String],
        response: String?,
        sessionId: SessionId?,
        now: Int
    ) throws -> [UsageOutcome] {
        try noteIds.map { id in
            guard let hitId = try FetchLatestHitIdOperation(
                noteId: id,
                since: now - lookbackSec,
                label: sessionId?.rawValue
            )
                .execute(db)
            else {
                throw UsageError.notSurfaced(id)
            }
            
            let outcome = UsageOutcome(
                noteId: id,
                signal: response == nil ? "reported" : "content_overlap",
                matched: try response.map { response in try overlaps(db, noteId: id, response: response) } ?? true
            )
            
            if outcome.matched {
                try SetHitUsedOperation(id: hitId, signal: outcome.signal, usedAt: now).execute(db)
            }
            
            return outcome
        }
    }
    
    // MARK: - Private
    private func overlaps(_ db: StoreTransaction, noteId: String, response: String) throws -> Bool {
        let responseTokens = tokens(response)
        
        guard !responseTokens.isEmpty else { return false }
        
        if response.contains(noteId) { return true }
        
        let header = try FetchNoteHeaderOperation(noteId: noteId).execute(db)
        let noteTokens = tokens("\(header?.title ?? "") \(header?.summary ?? "")")
        
        guard !noteTokens.isEmpty else { return false }
        
        return Double(noteTokens.intersection(responseTokens).count) / Double(noteTokens.count) >= Self.overlapFloor
    }
    
    private func tokens(_ text: String) -> Set<String> {
        Set(
            text.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { token in token.count >= 2 }
        )
    }
}
