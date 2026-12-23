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
    let kind: String
    let dismissCount: Int
    let wordCount: Int
    let sectionCount: Int
    let generation: Int
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
