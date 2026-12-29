//
//  DismissalPolicy.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// How much a note has to grow before what was decided of it is asked again.
struct DismissalPolicy: Sendable {
    // MARK: - Property
    let wordGrowth: Double
    let sectionGrowth: Double
    let growthFactor: Double
    
    // MARK: - Initializer
    init(_ genes: Genes) {
        wordGrowth = genes.double("habituation.word_growth")
        sectionGrowth = genes.double("habituation.section_growth")
        growthFactor = genes.double("habituation.growth_factor")
    }
    
    // MARK: - Public
    /// Each further dismissal of a finding raises both bars by `growthFactor`. One that kept no size has nothing to be
    /// outgrown.
    func stands(_ dismissal: Dismissal, wordCount: Int, sectionCount: Int) -> Bool {
        guard let dismissedWords = dismissal.wordCount, let dismissedSections = dismissal.sectionCount else { return true }
        
        let factor = pow(growthFactor, Double(max(dismissal.dismissCount - 1, 0)))
        let wordBar = rounded((1 + wordGrowth * factor) * Double(max(dismissedWords, 1)))
        let sectionBar = rounded(sectionGrowth * factor)
        
        return Double(wordCount) < wordBar && Double(sectionCount - dismissedSections) < sectionBar
    }
    
    // MARK: - Private
    /// Nine decimal places, so that a bar that is a whole number is met by that number.
    private func rounded(_ bar: Double) -> Double {
        (bar * 1e9).rounded() / 1e9
    }
}
