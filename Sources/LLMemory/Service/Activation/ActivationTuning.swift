//
//  ActivationTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// What the record of retrievals is tuned by, resolved from one brain.
///
/// The keys and their defaults live here and nowhere else. The operations
/// that group events into windows take these as numbers — how long a gap ends
/// a session is a judgement about attention, not something a row writer knows.
struct ActivationTuning: Sendable {
    // MARK: - Property
    /// The longest silence a brain can be set to end a window by.
    static let longestWindowGapSec = Genes.gene("activation.window_gap_sec").map { gene in Int(gene.max) } ?? 0
    
    /// Silence long enough to end one activity window and open the next.
    let windowGapSec: Int
    
    /// How long a window is kept after it ended. Its least is far longer than the most a window may go on.
    let retentionSec: Int
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        windowGapSec = brain.genes.int("activation.window_gap_sec")
        retentionSec = brain.genes.int("record.retention_days") * 86_400
    }
    
    // MARK: - Public
    // MARK: - Private
}
