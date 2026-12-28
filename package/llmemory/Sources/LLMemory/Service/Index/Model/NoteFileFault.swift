//
//  NoteFileFault.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A line of a note's file that says nothing, and where the file is.
public struct NoteFileFault: Equatable, Sendable, CustomStringConvertible {
    // MARK: - Property
    /// The file's path from the brain's home.
    public let path: String
    public let fault: FrontmatterFault
    
    public var description: String { "\(path): \(fault)" }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
