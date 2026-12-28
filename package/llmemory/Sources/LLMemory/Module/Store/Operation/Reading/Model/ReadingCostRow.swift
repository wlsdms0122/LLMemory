//
//  ReadingCostRow.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation

struct ReadingCostRow: Sendable {
    // MARK: - Property
    let noteId: String
    /// Both as last set, at `setAt`.
    let words: Double
    let openings: Double
    let setAt: Int
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
