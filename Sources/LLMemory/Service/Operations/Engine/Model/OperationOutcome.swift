//
//  OperationOutcome.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// One op's verdict inside an `OperationsResult` batch.
public struct OperationOutcome: Encodable, Sendable {
    // MARK: - Property
    public let op: String
    public let status: String
    public let note: String
    public let paths: [String]
    public let ids: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
