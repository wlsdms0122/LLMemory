//
//  WeighedLink.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A link that is still there, with what is left of its strength. An asserted link has none and weighs 1.
struct WeighedLink: Sendable {
    // MARK: - Property
    let link: LinkRow
    let strength: Double?
    let weight: Double
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
