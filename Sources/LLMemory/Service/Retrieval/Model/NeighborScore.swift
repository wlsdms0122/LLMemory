//
//  NeighborScore.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct NeighborScore: Sendable {
    // MARK: - Property
    public let id: String
    public let title: String
    public let summary: String?
    public let fts: Double
    public let entity: Double
    public let link: Double
    
    /// Rounded, so that sums equal but for their last bits are equal.
    public var score: Double { ((fts + entity + link) * 1e9).rounded() / 1e9 }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
