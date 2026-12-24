//
//  NoteReading.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What a note's file says, and the lines of it that say nothing.
struct NoteReading: Equatable, Sendable {
    // MARK: - Property
    let document: FrontmatterDocument
    let body: String
    /// In the order of lines, at most one a line.
    let faults: [FrontmatterFault]
    
    // MARK: - Initializer
    // MARK: - Public
    /// Whether the note says nothing under the key because what its file has there is not of its form.
    func isMalformed(_ key: String) -> Bool {
        faults.contains { fault in if case .malformed(key, _) = fault.reason { true } else { false } }
    }
    
    // MARK: - Private
}
