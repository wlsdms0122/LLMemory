//
//  ActivationTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// Tuning for the record of retrievals, resolved from one brain. Operations that group events into windows take these
/// as numbers. How long a gap ends a window is a judgement about attention, which a row writer does not have.
struct ActivationTuning: Sendable {
    // MARK: - Property
    /// The longest silence a brain can be set to end a window by.
    static let longestWindowGapSeconds = Genes.gene("activation.window_gap_sec").map { gene in Int(gene.max) } ?? 0
    
    /// Silence long enough to end one activity window and open the next.
    let windowGapSeconds: Int
    
    /// How long a window is kept after it ended. Its least is far longer than the most a window may go on.
    let retentionSeconds: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        windowGapSeconds = brain.genes.int("activation.window_gap_sec")
        retentionSeconds = brain.genes.int("record.retention_days") * 86_400
    }
    
    // MARK: - Public
    // MARK: - Private
}
