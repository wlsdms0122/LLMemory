//
//  FTSTerm.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

/// One thing the FTS index is asked for: every word with a beginning, and some words that are told apart from the rest.
struct FTSTerm: Sendable {
    // MARK: - Property
    let prefix: String
    /// Each starts with `prefix`. A row that has one is scored by it where that is the better score.
    let words: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
