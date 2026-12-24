//
//  ActivationTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

// What the activity derivation is tuned by, resolved from one brain.
//
// The keys and their defaults live here and nowhere else. The operations
// that group events into windows take these as numbers — how long a gap ends
// a session is a judgement about attention, not something a row writer knows.
struct ActivationTuning: Sendable {
    // MARK: - Property
    // Silence long enough to end one activity window and open the next.
    let windowGapSec: Int

    // How far back a retrieval hit may be and still be claimable as used.
    let usedLookbackSec: Int

    // How long a window is kept after it ended. Never shorter than what still reads one: a window that may go on, and
    // a hit that may be claimed as used.
    let windowRetentionSec: Int

    // MARK: - Initializer
    init(_ brain: BrainContext) {
        windowGapSec = brain.genes.int("activation.window_gap_sec")
        usedLookbackSec = brain.config.getInt("activation.used_lookback_sec", default: 86_400)
        windowRetentionSec = max(
            brain.config.getInt("activation.retention_days", default: 180) * 86_400,
            windowGapSec,
            usedLookbackSec
        )
    }

    // MARK: - Public
    // MARK: - Private
}
