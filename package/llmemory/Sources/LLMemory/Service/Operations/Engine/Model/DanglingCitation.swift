//
//  DanglingCitation.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import Foundation

/// A citation in the text of a note, of an id that is no note's any more.
public struct DanglingCitation: Encodable, Sendable, Equatable {
    // MARK: - Property
    /// The note whose text it is in.
    public let id: String
    public let cites: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
