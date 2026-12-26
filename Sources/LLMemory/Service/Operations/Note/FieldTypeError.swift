//
//  FieldTypeError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct FieldTypeError: Error, CustomStringConvertible {
    // MARK: - Property
    let field: String
    let expected: String
    /// The type and the value that were given.
    let got: String
    
    var description: String {
        "field '\(field)' must be a \(expected), got \(got)"
    }
    
    // MARK: - Initializer
    init(field: String, expected: String, got value: Any) {
        self.field = field
        self.expected = expected
        got = "\(type(of: value)): \(value)"
    }
    
    // MARK: - Public
    // MARK: - Private
}
