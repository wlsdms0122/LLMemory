//
//  ReadingCost.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation

/// What reading a note costs at a time (LLMEMORY-8).
struct ReadingCost: Sendable {
    // MARK: - Property
    let noteId: String
    let words: Double
    let openings: Double
    
    var wordsPerOpening: Double { openings > 0 ? words / openings : 0 }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
