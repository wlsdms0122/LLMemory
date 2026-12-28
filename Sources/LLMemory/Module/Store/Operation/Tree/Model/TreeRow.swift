//
//  TreeRow.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// One branch of the address space: a prefix and the number of notes under it. It encodes as the array [prefix, notes],
/// so readers depend on that order.
public struct TreeRow: Encodable, Sendable {
    // MARK: - Property
    public let prefix: String
    public let notes: Int
    
    // MARK: - Initializer
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        
        try container.encode(prefix)
        try container.encode(notes)
    }
    
    // MARK: - Private
}
