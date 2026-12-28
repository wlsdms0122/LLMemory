//
//  PrefixStats.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct PrefixStats: Sendable {
    // MARK: - Property
    public let total: Int
    public let stale: Int
    public let eager: Int
    public let averageWords: Double
    public let maxWords: Int
    public let averageSections: Double
    public let totalHits: Int
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
