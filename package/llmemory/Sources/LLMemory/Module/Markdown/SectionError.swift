//
//  SectionError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

enum SectionError: Error, CustomStringConvertible {
    case parse(String)
    case notFound(String)
    case ambiguous(String)
    case guarded(String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .parse(message), let .notFound(message), let .ambiguous(message),
            let .guarded(message):
            return message
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
