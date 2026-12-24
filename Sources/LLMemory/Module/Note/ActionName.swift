//
//  ActionName.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The name of an action a note may govern.
struct ActionName: Sendable, Hashable {
    // MARK: - Property
    private static let regex = try! NSRegularExpression(pattern: #"^[a-z][a-z0-9_]*\z"#)
    
    let rawValue: String
    
    // MARK: - Initializer
    init?(_ rawValue: String) {
        let range = NSRange(location: 0, length: (rawValue as NSString).length)
        
        guard Self.regex.firstMatch(in: rawValue, range: range) != nil else { return nil }
        
        self.rawValue = rawValue
    }
    
    // MARK: - Public
    // MARK: - Private
}
