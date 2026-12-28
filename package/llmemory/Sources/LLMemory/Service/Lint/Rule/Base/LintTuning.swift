//
//  LintTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// The thresholds the note rules judge by, resolved from one brain's genes. What counts as an oversized note is a lint
/// judgement, so the store operation that reads the corpus takes these as numbers.
struct LintTuning: Sendable {
    // MARK: - Property
    // Word count above which a note is reported as oversized.
    let oversizedWords: Int
    
    // How many dated sections a note needs before unbounded growth is claimed.
    let growthMinDatedSections: Int
    
    // How many notes share a stem before they are treated as a family.
    let fragmentMinFamily: Int
    let plasticity: LinkPlasticity
    
    // MARK: - Initializer
    init(_ brain: BrainContext) {
        plasticity = LinkPlasticity(brain.genes)
        oversizedWords = brain.genes.int("lint.oversized_words")
        growthMinDatedSections = brain.genes.int("lint.growth_min_dated_sections")
        fragmentMinFamily = brain.genes.int("lint.fragment_min_family")
    }
    
    // MARK: - Public
    // MARK: - Private
}
