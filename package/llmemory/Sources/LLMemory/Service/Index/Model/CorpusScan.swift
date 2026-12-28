//
//  CorpusScan.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What the files of a cortex say, as one look over all of them found it.
struct CorpusScan: Sendable {
    // MARK: - Property
    let notes: [ScannedNote]
    /// The Markdown files that are at no note's place, by their paths from the brain's home.
    let strays: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
