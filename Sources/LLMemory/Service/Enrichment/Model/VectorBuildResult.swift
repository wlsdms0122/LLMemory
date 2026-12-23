//
//  VectorBuildResult.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct VectorBuildResult: Sendable {
    // MARK: - Property
    public let noteCount: Int
    public let dim: Int
    public let builtAt: Int
    public let skipped: Bool
    public let reason: String

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
