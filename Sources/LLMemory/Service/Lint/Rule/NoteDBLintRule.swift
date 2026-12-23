//
//  NoteDBLintRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

protocol NoteDBLintRule: LintRuleMeta {
    func check(_ db: StoreTransaction, _ brain: BrainContext, note: NoteLintInput) throws -> [LintFinding]
}
