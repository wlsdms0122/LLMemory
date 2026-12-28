//
//  LintDismissalKind.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The dismissal kind of a lint code, spelled `lint:<code>`.
struct LintDismissalKind: RawRepresentable, Hashable, Sendable {
    // MARK: - Property
    static let prefix = "lint:"
    
    let code: String
    
    var rawValue: String { Self.prefix + code }
    
    // MARK: - Initializer
    init?(rawValue: String) {
        guard rawValue.hasPrefix(Self.prefix) else { return nil }
        
        code = String(rawValue.dropFirst(Self.prefix.count))
    }
    
    init(code: String) {
        self.code = code
    }
    
    // MARK: - Public
    // MARK: - Private
}
