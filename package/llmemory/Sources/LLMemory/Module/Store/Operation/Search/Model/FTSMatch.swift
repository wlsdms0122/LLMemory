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
    /// Any of the terms may match, and a row scores the sum of what it scores for each.
    case terms([FTSTerm])
    
    /// A query for the `entry` that matches and its `score`, less for a better match, or nil when nothing is asked for.
    var query: (sql: String, arguments: [String])? {
        switch self {
        case let .raw(query):
            let expression = query.trimmingCharacters(in: .whitespacesAndNewlines)
            
            return expression.isEmpty ? nil : (Self.matchSQL, [expression.composed])
        
        case let .terms(terms):
            let expressions = terms
                .filter { term in !term.prefix.isEmpty }
                .map { term in [quoted(term.prefix) + "*"] + term.words.map(quoted) }
            
            guard !expressions.isEmpty else { return nil }
            
            let scores = expressions.map { expressions in
                let matches = Array(repeating: Self.matchSQL, count: expressions.count)
                    .joined(separator: " UNION ALL ")
                
                return "SELECT entry, MIN(score) AS score FROM (\(matches)) GROUP BY entry"
            }
            
            return (
                "SELECT entry, SUM(score) AS score FROM (\(scores.joined(separator: " UNION ALL "))) GROUP BY entry",
                expressions.flatMap { expressions in expressions }
            )
        }
    }
    
    /// The error for an expression SQLite refused. Terms are quoted and cannot come out malformed, so a failure there is
    /// about something else.
    var rejection: Error? {
        guard case let .raw(query) = self else { return nil }
        
        return FTSMatchError.invalidRawQuery(query.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    
    private static let matchSQL = "SELECT rowid AS entry, rank AS score FROM notes_fts WHERE notes_fts MATCH ?"
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
    private func quoted(_ word: String) -> String {
        "\"\(word.replacingOccurrences(of: "\"", with: ""))\""
    }
}
