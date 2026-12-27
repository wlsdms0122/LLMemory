//
//  FTSMatchError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

enum FTSMatchError: LocalizedError {
    case invalidRawQuery(String)
    
    // MARK: - Property
    var errorDescription: String? {
        switch self {
        case let .invalidRawQuery(query):
            "invalid FTS5 expression (--raw): \(query)"
                + " (check quotes/operators, see `query search --help`)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
