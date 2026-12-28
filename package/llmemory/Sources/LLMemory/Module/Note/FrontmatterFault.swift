//
//  FrontmatterFault.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A line of a note's file that says nothing, since it is of no form a line can have.
public struct FrontmatterFault: Error, Equatable, Sendable, CustomStringConvertible {
    public enum Reason: Equatable, Sendable {
        case notUTF8
        case unclosed
        case noField
        case repeated(key: String)
        case address
        case malformed(key: String, expected: String)
    }
    
    // MARK: - Property
    /// The number of the line in the file, from 1.
    public let line: Int
    public let reason: Reason
    
    public var description: String {
        switch reason {
        case .notUTF8:
            return "line \(line): bytes that are not UTF-8"
        
        case .unclosed:
            return "line \(line): front matter is opened and never closed by a line '---'"
        
        case .noField:
            return "line \(line): not a 'key: value' field"
        
        case let .repeated(key):
            return "line \(line): '\(key)' is given again further down, and the last one counts"
        
        case .address:
            return "line \(line): 'id' is not a field, since the note's id is where its file is"
        
        case let .malformed(key, expected):
            return "line \(line): '\(key)' must be \(expected)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
