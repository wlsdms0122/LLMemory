//
//  SingleTagRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Tags are the only classification a note has, so one tag means one way in.
/// A note that is otherwise connected but carries a single label is reachable
/// from one context only — that is under-classification, not minimalism.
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
                .flatMap { weighed in [weighed.link.src, weighed.link.dst] }
        )
        
        return try FetchFragmentationRowsOperation().execute(db)
            .filter { row in
                !(!linked.contains(row.nid) && row.entN == 0 && row.tagN <= 1) && row.tagN <= 1
            }
            .map { row in
                .init("a single tag — one label is one way in", target: .note(row.nid))
            }
    }
    
    // MARK: - Private
}
