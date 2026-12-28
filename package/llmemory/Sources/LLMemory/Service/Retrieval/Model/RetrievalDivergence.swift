//
//  RetrievalDivergence.swift
//  LLMemory
//
//  Created by JSilver on 10/12/26.
//

import Foundation

/// One logged query whose two replays disagreed, with the rankings they each
/// produced. The query is rendered rather than carried as its inputs: what a
/// reader of a replay needs is to recognise the query, not to run it again.
struct RetrievalDivergence {
    // MARK: - Property
    let query: String
    let baseline: [String]
    let candidate: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
