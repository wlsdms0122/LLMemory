//
//  PastDismissal.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// A dismissal that declined a change the finding it comes with asks for.
public struct PastDismissal: Encodable, Equatable, Sendable {
    public enum CodingKeys: String, CodingKey {
        case finding, reason, stands
        case wordCount = "word_count"
        case sectionCount = "section_count"
        case dismissedAt = "dismissed_at"
    }
    
    // MARK: - Property
    public let finding: String
    public let reason: String?
    /// What the note had when it was dismissed, for a finding about a note.
    public let wordCount: Int?
    public let sectionCount: Int?
    public let dismissedAt: Int
    public let stands: Bool
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
