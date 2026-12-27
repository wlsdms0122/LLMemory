//
//  SummaryLongRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct SummaryLongRule: NoteLintRule {
    // MARK: - Property
    /// The most characters a summary has without a finding.
    static let limit = 80
    
    let code = "summary-long"
    let severity = LintSeverity.warn
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ note: NoteLintInput, _ index: LintCorpusIndex) -> [LintFinding] {
        guard note.frontmatter.summary.count > Self.limit else { return [] }
        
        return [.init("summary \(note.frontmatter.summary.count) chars (recommended ≤\(Self.limit))")]
    }
    
    // MARK: - Private
}
