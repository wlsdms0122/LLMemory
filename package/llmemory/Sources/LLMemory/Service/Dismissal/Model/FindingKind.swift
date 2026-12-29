//
//  FindingKind.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// What a finding is called where a caller answers it. A warning is spelled `lint:<code>`.
enum FindingKind: RawRepresentable, Hashable, Sendable {
    case split
    case costly
    case warning(code: String)
    
    // MARK: - Property
    static let candidates: [FindingKind] = [.split, .costly]
    
    private static let warningPrefix = "lint:"
    
    var rawValue: String {
        switch self {
        case .split:
            return "split"
        
        case .costly:
            return "costly"
        
        case let .warning(code):
            return Self.warningPrefix + code
        }
    }
    
    // MARK: - Initializer
    init?(rawValue: String) {
        if let candidate = Self.candidates.first(where: { kind in kind.rawValue == rawValue }) {
            self = candidate
        } else if rawValue.hasPrefix(Self.warningPrefix) {
            self = .warning(code: String(rawValue.dropFirst(Self.warningPrefix.count)))
        } else {
            return nil
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
