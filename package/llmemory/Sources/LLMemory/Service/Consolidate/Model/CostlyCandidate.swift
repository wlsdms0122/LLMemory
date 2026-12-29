//
//  CostlyCandidate.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation

/// A note by what reading it costs (LLMEMORY-8).
public struct CostlyCandidate: Sendable {
    // MARK: - Property
    public let id: String
    public let title: String
    public let wordCount: Int
    public let sectionCount: Int
    public let wordsPerDay: Double
    public let wordsPerOpening: Double
    /// Of the words given back of every note.
    public let share: Double
    public let reason: String
    public let dismissals: [PastDismissal]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
