//
//  EntityHinting.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Finds the spans of a text that may name something the corpus already holds, such as a ticket code, a product or a
/// person. The results are hints only, so the receiver still has to find the entity.
public protocol EntityHinting: Sendable {
    func hints(in text: String) -> [String]
}
