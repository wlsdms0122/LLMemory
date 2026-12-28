//
//  KeywordExtracting.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Picks the words in a text that carry what it is about. Callers depend on this question, not on how it is answered.
///
/// `limit` is chosen by the caller, since different uses want different amounts of the same text.
public protocol KeywordExtracting: Sendable {
    func keywords(in text: String, limit: Int) -> [String]
}
