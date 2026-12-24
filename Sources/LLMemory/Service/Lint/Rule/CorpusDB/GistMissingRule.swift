//
//  GistMissingRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct GistMissingRule: CorpusDBLintRule {
    // MARK: - Property
    let code = "gist-missing"
    let severity = LintSeverity.warn
    
    private let families = NoteFamilyIndex()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ db: StoreTransaction, _ tuning: LintTuning) throws -> [LintFinding] {
        try families.families(db, minFamily: tuning.fragmentMinFamily).compactMap { family in
            guard !family.hasIndex, let stem = family.stem else { return nil }
            
            return .init(
                "`\(stem)` family (\(family.members.count) members) has no index note — "
                    + "a split family needs a note above that says which member to open. "
                    + "Write `\(stem)` as that note and have the members cite it",
                target: .note(family.key),
                key: "gist:\(stem)"
            )
        }
    }
    
    // MARK: - Private
}
