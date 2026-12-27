//
//  LinkLearner.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Links the notes read together in each activity window that has closed. What is learned is the same however often this
/// runs, as long as it runs before anything about the notes changes.
struct LinkLearner: Sendable {
    private struct Pair: Hashable {
        // MARK: - Property
        let source: String
        let destination: String
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    /// Windows that ended before this time have given their evidence.
    private static let watermarkKey = "links.learned_until"
    
    let plasticity: LinkPlasticity
    let windowGapSeconds: Int
    let retentionSeconds: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        let activation = ActivationTuning(brain)
        
        plasticity = LinkPlasticity(brain.genes)
        windowGapSeconds = activation.windowGapSeconds
        retentionSeconds = activation.retentionSeconds
    }
    
    // MARK: - Public
    func learn(_ db: StoreTransaction, now: Int) throws {
        let windows = try closedWindows(db, now: now)
        guard let last = windows.last else { return }
        
        let learnable = Set(try FetchNoteIdsOperation(priority: "lazy").execute(db))
        
        // Windows that end together are dated together, so their gains count as one.
        for (endedAt, windows) in Dictionary(grouping: windows, by: \.endedAt).sorted(by: { $0.key < $1.key }) {
            try learn(db, readTogether: windows.map { window in window.noteIds.filter(learnable.contains) }, at: endedAt)
        }
        
        // A window that ends at the same time closes at the same time, so none is left behind.
        try SetMetaValueOperation(key: Self.watermarkKey, value: String(last.endedAt + 1)).execute(db)
    }
    
    /// Whether a window that has closed by `now` still has evidence to give.
    func isBehind(_ db: StoreTransaction, now: Int) throws -> Bool {
        try !closedWindows(db, now: now).isEmpty
    }
    
    /// Removes what is stored of the links that were already forgotten when the oldest open window could have ended. A
    /// window still open may date its evidence that far back, where a link forgotten since then was still there.
    func removeForgotten(_ db: StoreTransaction, now: Int) throws -> Int {
        try LinkWriter(plasticity: plasticity).removeForgotten(db, at: now - windowGapSeconds)
    }
    
    /// Removes the windows that are past, with what was retrieved in them. It comes after `learn`, for one that has not
    /// given its evidence would take it along.
    func removePastWindows(_ db: StoreTransaction, now: Int) throws -> Int {
        try PruneActivityWindowsOperation(endedBefore: now - retentionSeconds).execute(db)
    }
    
    // MARK: - Private
    /// The windows notes were opened in that have closed and have not given their evidence.
    private func closedWindows(_ db: StoreTransaction, now: Int) throws -> [WindowHits] {
        let learnedUntil = Int(try FetchMetaValueOperation(key: Self.watermarkKey).execute(db) ?? "") ?? 0
        
        return try FetchWindowHitsOperation(
            role: .opened,
            endedFrom: learnedUntil,
            endedBefore: now - windowGapSeconds
        )
            .execute(db)
    }
    
    private func learn(_ db: StoreTransaction, readTogether groups: [[String]], at endedAt: Int) throws {
        var gains: [Pair: Double] = [:]
        
        for noteIds in groups {
            let gain = plasticity.gain(noteCount: noteIds.count)
            let ordered = noteIds.sorted()
            
            for (index, source) in ordered.enumerated() {
                for destination in ordered.dropFirst(index + 1) { gains[Pair(source: source, destination: destination), default: 0] += gain }
            }
        }
        guard !gains.isEmpty else { return }
        
        let links = try FetchLinksAmongOperation(groups.flatMap { noteIds in noteIds }, kind: .cooccur).execute(db)
            .reduce(into: [Pair: LinkRow]()) { links, link in links[Pair(source: link.source, destination: link.destination)] = link }
        let writer = LinkWriter(plasticity: plasticity)
        
        for (pair, gain) in gains {
            try writer.reinforce(
                db,
                links[pair],
                source: pair.source,
                destination: pair.destination,
                kind: .cooccur,
                by: gain,
                at: endedAt
            )
        }
    }
}
