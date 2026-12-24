//
//  FTSMatch.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// What the FTS index is asked to match.
enum FTSMatch {
    // MARK: - Property
    /// The caller's own FTS5 expression. It is the only case that can be malformed.
    case raw(String)
    /// Beginnings of words, any of which may match. They are quoted here, so none of them can change what is asked.
    case prefixes([String])
    
    var expression: String? {
        switch self {
        case let .raw(query):
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            
            return trimmed.isEmpty ? nil : trimmed
            
        case let .prefixes(prefixes):
            let parts = prefixes
                .filter { prefix in !prefix.isEmpty }
                .map { prefix in "\"\(prefix.replacingOccurrences(of: "\"", with: ""))\"*" }
            
            return parts.isEmpty ? nil : parts.joined(separator: " OR ")
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// The error for an expression SQLite refused. Prefixes cannot come out malformed, so a failure there is about
    /// something else.
    func rejection(_ expression: String) -> Error? {
        guard case .raw = self else { return nil }
        
        return FTSMatchError.invalidRawQuery(expression)
    }
    
    // MARK: - Private
}
