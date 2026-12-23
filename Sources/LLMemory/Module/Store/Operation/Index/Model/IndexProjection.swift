//
//  IndexProjection.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What the index holds about notes beside their own rows.
struct IndexProjection: Sendable {
    // MARK: - Property
    let tagsByNote: [String: Set<String>]
    let extraByNote: [String: [String: String]]
    let actionsByNote: [String: Set<String>]
    let ftsIds: Set<String>
    /// The notes whose title row is in the full-text index, not only their sections.
    let ftsHeadIds: Set<String>
    let links: [IndexedLink]
    /// The ids something is kept under, whether or not the note's file is away.
    let identities: Set<String>
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
