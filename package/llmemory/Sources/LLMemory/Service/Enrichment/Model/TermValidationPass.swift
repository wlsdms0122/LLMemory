//
//  TermValidationPass.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct TermValidationPass: Sendable {
    // MARK: - Property
    public var activated: Int = 0
    public var rejected: Int = 0
    public var stillPending: Int = 0
    public var rejectBreakdown: [String: Int] = [:]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
