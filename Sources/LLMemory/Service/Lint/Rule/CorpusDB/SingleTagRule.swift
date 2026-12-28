//
//  SingleTagRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Warns on a note with at most one tag, which leaves it under-classified. A note with no links, no entities and at
/// most one tag is deliberately skipped.
struct SingleTagRule: CorpusDBLintRule {
    // MARK: - Property
    let code = "tag-underclassified"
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
            .filter { row in
                !(!linked.contains(row.nid) && row.entN == 0 && row.tagN <= 1) && row.tagN <= 1
            }
            .map { row in
                .init("a single tag: one label is one way in", target: .note(row.nid))
            }
    }
    
    // MARK: - Private
}
