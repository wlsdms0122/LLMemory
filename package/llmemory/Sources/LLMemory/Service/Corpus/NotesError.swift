//
//  NotesError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

enum NotesError: Error, CustomStringConvertible {
    case unknownIds([String])
    case invalidAction(String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .unknownIds(ids):
            return "unknown id: \(ids.joined(separator: ", "))"
        
        case let .invalidAction(action):
            return "invalid action name: '\(action)' (a letter a-z, then letters, digits and _)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
