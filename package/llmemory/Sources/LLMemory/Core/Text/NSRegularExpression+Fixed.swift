//
//  NSRegularExpression+Fixed.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

import Foundation

extension NSRegularExpression {
    // MARK: - Property
    // MARK: - Initializer
    /// A pattern that is written in the source. One that does not compile is a mistake in the source, and ends the process.
    static func fixed(_ pattern: String, options: Options = []) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: options)
    }
    
    // MARK: - Public
    // MARK: - Private
}
