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
    /// dismissals raise that bar by `habituation.growth_factor`, which is held at 1.0 or more so the bar never drops.
    func gate(
        _ dismissal: Dismissal?,
        config: Config,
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
        
        let growthFactor = max(1.0, config.getDouble("habituation.growth_factor", default: 1.5))
        let factor = pow(growthFactor, Double(max(dismissal.dismissCount - 1, 0)))
        let wordGrowth = max(0.0, config.getDouble("habituation.word_growth", default: 0.5))
            * factor
        let sectionGrowth = max(0.0, config.getDouble("habituation.section_growth", default: 2.0))
            * factor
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
