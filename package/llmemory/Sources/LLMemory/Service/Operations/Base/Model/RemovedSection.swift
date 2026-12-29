//
//  RemovedSection.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// A section that an operation took out of a note, or ended with it, without being asked for it by name.
public struct RemovedSection: Encodable, Sendable, Equatable {
    // MARK: - Property
    public let id: String
    /// Its path, as an operation takes it.
    public let section: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
