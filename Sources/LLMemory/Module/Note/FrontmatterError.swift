//
//  FrontmatterError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A value that no line of front matter could hold.
enum FrontmatterError: Error, CustomStringConvertible, Equatable {
    case unwritable(key: String, value: String, expected: String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .unwritable(key, value, expected):
            return "'\(key)' must be \(expected), got: \(value.debugDescription)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
