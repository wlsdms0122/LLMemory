//
//  RequestJournalError.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

enum RequestJournalError: Error, CustomStringConvertible {
    case notPutBack(path: String, reason: String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .notPutBack(path, reason):
            "a request was cut short, and \(path) cannot be put back as it was before it: \(reason)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
