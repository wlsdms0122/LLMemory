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
    // MARK: - Property
    private struct Pair: Hashable {
        // MARK: - Property
        let src: String
        let dst: String
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    /// Windows that ended before this time have given their evidence.
    private static let watermarkKey = "links.learned_until"
    
    let plasticity: LinkPlasticity
    let windowGapSec: Int
    let windowRetentionSec: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        let activation = ActivationTuning(brain)
        
        plasticity = LinkPlasticity(brain.genes)
        windowGapSec = activation.windowGapSec
        windowRetentionSec = activation.windowRetentionSec
    }
    
    // MARK: - Public
    func learn(_ db: StoreTransaction, now: Int) throws {
        try ActivityWindowDeriver(windowGapSec: windowGapSec).derive(db)
        
        let windows = try closedWindows(db, now: now)
        guard let last = windows.last else { return }
        
        let learnable = Set(try FetchNoteIdsOperation(priority: "lazy").execute(db))
        
        // Windows that end together are dated together, so their gains count as one.
        for (endedAt, windows) in Dictionary(grouping: windows, by: \.endedAt).sorted(by: { $0.key < $1.key }) {
            try learn(db, readTogether: windows.map { window in window.noteIds.filter(learnable.contains) }, at: endedAt)
        }
        
        // A window that ends at the same time closes at the same time, so none is left behind.
        try SetConfigValueOperation(key: Self.watermarkKey, value: String(last.endedAt + 1)).execute(db)
    }
    
    /// Whether a window that has closed by `now` may still have evidence to give.
    func isBehind(_ db: StoreTransaction, now: Int) throws -> Bool {
        try ActivityWindowDeriver(windowGapSec: windowGapSec).hasEvents(db, before: now - windowGapSec)
            || !closedWindows(db, now: now).isEmpty
    }
    
    /// Removes what is stored of the links that were already forgotten when the oldest open window could have ended. A
    /// window still open may date its evidence that far back, where a link forgotten since then was still there.
    func removeForgotten(_ db: StoreTransaction, now: Int) throws -> Int {
        try LinkWriter(plasticity: plasticity).removeForgotten(db, at: now - windowGapSec)
    }
    
    /// Removes the windows that ended longer ago than they are kept. It comes after `learn`, for one that has not given
    /// its evidence would take it along.
    func removeLearnedWindows(_ db: StoreTransaction, now: Int) throws -> Int {
        try PruneActivityWindowsOperation(endedBefore: now - windowRetentionSec).execute(db)
    }
    
    // MARK: - Private
    /// The windows notes were opened in that have closed and have not given their evidence.
    private func closedWindows(_ db: StoreTransaction, now: Int) throws -> [WindowHits] {
        let learnedUntil = Int(try FetchConfigValueOperation(key: Self.watermarkKey, default: "0").execute(db)) ?? 0
        
        return try FetchWindowHitsOperation(
            command: RetrievalCommand.get.rawValue,
            endedFrom: learnedUntil,
            endedBefore: now - windowGapSec
        )
            .execute(db)
    }
    
    private func learn(_ db: StoreTransaction, readTogether groups: [[String]], at endedAt: Int) throws {
        var gains: [Pair: Double] = [:]
        
        for noteIds in groups {
            let gain = plasticity.gain(noteCount: noteIds.count)
            let ordered = noteIds.sorted()
            
            for (index, src) in ordered.enumerated() {
                for dst in ordered.dropFirst(index + 1) { gains[Pair(src: src, dst: dst), default: 0] += gain }
            }
        }
        guard !gains.isEmpty else { return }
        
        let links = try FetchLinksAmongOperation(groups.flatMap { noteIds in noteIds }, kind: .cooccur).execute(db)
            .reduce(into: [Pair: LinkRow]()) { links, link in links[Pair(src: link.src, dst: link.dst)] = link }
        let writer = LinkWriter(plasticity: plasticity)
        
        for (pair, gain) in gains {
            try writer.reinforce(
                db,
                links[pair],
                src: pair.src,
                dst: pair.dst,
                kind: .cooccur,
                by: gain,
                at: endedAt
            )
        }
    }
}
