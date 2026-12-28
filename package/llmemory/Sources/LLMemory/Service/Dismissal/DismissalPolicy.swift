//
//  DismissalPolicy.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct DismissalPolicy: Sendable {
    // MARK: - Property
    static let dismissibleKinds: Set<String> = ["split", "costly"]
    
    // MARK: - Initializer
    // MARK: - Public
    /// A dismissed finding surfaces again once its words or sections have grown enough, or after a corpus reorg. Repeat
    /// dismissals raise that bar by `habituation.growth_factor`.
    func gate(
        _ dismissal: Dismissal?,
        genes: Genes,
        currentWords: Int,
        currentSections: Int,
        globalGeneration: Int
    ) -> DismissalVerdict {
        guard let dismissal else { return DismissalVerdict(surface: true, annotation: nil) }
        
        if dismissal.generation < globalGeneration {
            return DismissalVerdict(
                surface: true,
                annotation: "dismissed \(dismissal.dismissCount)x → reopened by a corpus reorg"
            )
        }
        
        let growthFactor = genes.double("habituation.growth_factor")
        let factor = pow(growthFactor, Double(max(dismissal.dismissCount - 1, 0)))
        let wordGrowth = genes.double("habituation.word_growth") * factor
        let sectionGrowth = genes.double("habituation.section_growth") * factor
        let baseWords = max(dismissal.wordCount, 1)
        let wordRatio = Double(currentWords) / Double(baseWords)
        let sectionDelta = currentSections - dismissal.sectionCount
        let neededRatio = 1.0 + wordGrowth
        
        if wordRatio >= neededRatio || Double(sectionDelta) >= sectionGrowth {
            let percent = Int((wordRatio - 1.0) * 100)
            
            return DismissalVerdict(
                surface: true,
                annotation: "dismissed \(dismissal.dismissCount)x at \(dismissal.wordCount)w/\(dismissal.sectionCount)s → "
                    + "now \(currentWords)w/\(currentSections)s (\(percent >= 0 ? "+" : "")\(percent)%w)"
            )
        }
        
        return DismissalVerdict(surface: false, annotation: nil)
    }
    
    func corpusGate(_ dismissal: Dismissal?, globalGeneration: Int) -> DismissalVerdict {
        guard let dismissal else { return DismissalVerdict(surface: true, annotation: nil) }
        
        if dismissal.generation < globalGeneration {
            return DismissalVerdict(
                surface: true,
                annotation: "dismissed \(dismissal.dismissCount)x → reopened by a corpus reorg"
            )
        }
        
        return DismissalVerdict(surface: false, annotation: nil)
    }
    
    // MARK: - Private
}
