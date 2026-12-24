//
//  CollidingCorpusRule.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory

/// A broken corpus rule: its two findings claim one identity.
struct CollidingCorpusRule: CorpusDBLintRule {
    // MARK: - Property
    let code = "tag-near-duplicate"
    let severity = LintSeverity.warn
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ db: StoreTransaction, _ tuning: LintTuning) throws -> [LintFinding] {
        [
            .init("one", target: .corpus("tag-pair:a|b"), key: "pair:a|b"),
            .init("two", target: .corpus("tag-pair:a|b"), key: "pair:a|b")
        ]
    }
    
    // MARK: - Private
}
