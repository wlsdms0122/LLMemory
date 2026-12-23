//
//  CorpusDBLintRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

protocol CorpusDBLintRule: LintRuleMeta {
    func check(_ db: StoreTransaction, _ tuning: LintTuning) throws -> [LintFinding]
}
