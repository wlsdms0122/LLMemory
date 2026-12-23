//
//  LinkRow.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

struct LinkRow: Sendable {
    // MARK: - Property
    let src: String
    let dst: String
    let kind: String
    /// The strength last set and when, or nil for a link that has none.
    let strength: Double?
    let strengthenedAt: Int?
    let createdAt: Int
    let provenance: String?
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
