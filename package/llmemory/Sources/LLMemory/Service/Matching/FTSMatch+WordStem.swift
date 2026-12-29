//
//  FTSMatch+WordStem.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

extension FTSMatch {
    // MARK: - Property
    // MARK: - Initializer
    /// Looks for every word that starts with a stem, and for the words it was cut from by themselves (LLMEMORY-3).
    init(_ stems: [WordStem]) {
        self = .terms(stems.map { stem in FTSTerm(prefix: stem.text, words: stem.words) })
    }
    
    // MARK: - Public
    // MARK: - Private
}
