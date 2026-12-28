//
//  FieldTypoRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// A custom field is not a defect by itself. A near miss is: `summry:` parses fine, lands in `extra`, and leaves the
/// real summary empty. So only a field within edit distance 1 of a known field is reported.
struct FieldTypoRule: NoteLintRule {
    // MARK: - Property
    let code = "field-typo"
    let severity = LintSeverity.warn
    
    private let distance = EditDistance()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ note: NoteLintInput, _ index: LintCorpusIndex) -> [LintFinding] {
        note.frontmatter.extra.keys.sorted().compactMap { field in
            guard let known = Frontmatter.knownFields.first(
                where: { known in distance.withinOne(field, known) }
            )
            else {
                return nil
            }
            
            return .init(
                "custom field '\(field)' is one edit from '\(known)'. Is it a typo, or meant as its own field?",
                key: "field:\(field)"
            )
        }
    }
    
    // MARK: - Private
}
