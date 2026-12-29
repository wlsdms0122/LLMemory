//
//  Dismissal.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A keep-decision as the store holds it: how often it was made, and what the note looked like at the time.
struct Dismissal: Sendable {
    // MARK: - Property
    /// The note id or the corpus key the decision is about.
    let subject: String
    let kind: String
    /// Which finding of the kind it is about, where one subject may have several. Empty where it has one.
    let finding: String
    let dismissCount: Int
    /// What the note had then. What is about the corpus has neither.
    let wordCount: Int?
    let sectionCount: Int?
    let reason: String?
    let dismissedAt: Int
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
