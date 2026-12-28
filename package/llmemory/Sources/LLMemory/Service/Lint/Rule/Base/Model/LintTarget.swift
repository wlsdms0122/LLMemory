//
//  LintTarget.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation

public enum LintTarget: Equatable, Hashable, Sendable {
    case note(String)
    case corpus(String)
    
    // MARK: - Property
    public var db: String {
        switch self {
        case .note:
            return "note"
        
        case .corpus:
            return "corpus"
        }
    }
    
    public var subject: String {
        switch self {
        case let .note(subject), let .corpus(subject):
            return subject
        }
    }
    
    var storageKey: String { "\(db)\u{0}\(subject)" }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
