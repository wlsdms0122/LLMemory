//
//  RequestJournalEntry.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// What was at a place of a brain, by its path from the brain's home, so that it holds where the brain is moved.
struct RequestJournalEntry: Codable {
    // MARK: - Property
    let path: String
    let content: FileSnapshot.Content
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
