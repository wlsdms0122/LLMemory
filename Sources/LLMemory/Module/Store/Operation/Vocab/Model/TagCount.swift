//
//  TagCount.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Encodes as the two-element array `[tag, count]`. Synthesized encoding would emit a keyed object and change the
/// output shape.
public struct TagCount: Encodable, Sendable {
    // MARK: - Property
    public let tag: String
    public let count: Int
    
    // MARK: - Initializer
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        
        try container.encode(tag)
        try container.encode(count)
    }
    
    // MARK: - Private
}
