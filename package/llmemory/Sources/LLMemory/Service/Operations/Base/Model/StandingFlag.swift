//
//  StandingFlag.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// A flag that a note still carries after a finding of it was dismissed.
public struct StandingFlag: Encodable, Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let kind: String
    public let reason: String?
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
