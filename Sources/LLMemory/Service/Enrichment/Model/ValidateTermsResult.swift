//
//  ValidateTermsResult.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

public struct ValidateTermsResult: Sendable {
    // MARK: - Property
    public let activated: Int
    public let rejected: Int
    public let stillPending: Int
    public let staleRejected: Int
    public let rejectBreakdown: [String: Int]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
