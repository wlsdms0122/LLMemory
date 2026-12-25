//
//  EntityHit.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// A note that names an entity.
public struct EntityHit: Sendable {
    // MARK: - Property
    /// How the note was used, as `last_seen_at` and `hit_count`. One that was never retrieved was last seen when it was made.
    static let usageSQL = "MAX(u.last_retrieved_at, u.created_at) AS last_seen_at, u.hit_count"
    
    public let entity: String
    public let noteId: String
    public let lastSeenAt: Int
    public let hitCount: Int
    public let title: String?
    public let summary: String?

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
