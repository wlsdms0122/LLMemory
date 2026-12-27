//
//  RetrievalReplayResult.swift
//  LLMemory
//
//  Created by JSilver on 10/12/26.
//

import Foundation

/// What a replay found. The divergences are a sample, so the counts are
/// reported separately: how many queries parted is not how many are listed.
struct RetrievalReplayResult {
    // MARK: - Property
    let replayed: Int
    let changed: Int
    let divergences: [RetrievalDivergence]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
