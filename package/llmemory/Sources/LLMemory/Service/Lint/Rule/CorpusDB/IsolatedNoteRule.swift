//
//  IsolatedNoteRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct IsolatedNoteRule: CorpusDBLintRule {
    // MARK: - Property
    let code = "isolated"
    let severity = LintSeverity.warn
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ db: StoreTransaction, _ tuning: LintTuning) throws -> [LintFinding] {
        let linked = Set(
            try LinkReader(plasticity: tuning.plasticity)
                .links(db, at: Int(Date().timeIntervalSince1970))
                .flatMap { weighed in [weighed.link.source, weighed.link.destination] }
        )
        
        return try FetchFragmentationRowsOperation().execute(db)
            .filter { row in !linked.contains(row.nid) && row.entN == 0 && row.tagN <= 1 }
            .map { row in
                .init("no links, no entities, ≤1 tag (orphan)", target: .note(row.nid))
            }
    }
    
    // MARK: - Private
}
