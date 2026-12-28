//
//  PairWeight.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What two notes are to each other, over every link between them.
struct PairWeight: Sendable {
    // MARK: - Property
    let first: String
    let second: String
    let weight: Double
    
    /// The weight a ranking reads, in which being siblings counts for less than it weighs.
    let rankWeight: Double
    
    // MARK: - Initializer
    // MARK: - Public
    func other(than noteId: String) -> String {
        first == noteId ? second : first
    }
    
    // MARK: - Private
}
