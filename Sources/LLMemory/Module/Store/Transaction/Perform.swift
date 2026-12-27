//
//  Perform.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// An operation whose work is a closure. It is meant for a body that only orchestrates other operations for one caller.
/// A query bundle that can be reused gets its own named type.
public struct Perform<Result: Sendable>: StoreOperation {
    // MARK: - Property
    public typealias Parameter = @Sendable (StoreTransaction) throws -> Result
    
    public let readOnly: Bool
    
    private let body: @Sendable (StoreTransaction) throws -> Result
    
    // MARK: - Initializer
    public init(readOnly: Bool = false, _ body: @escaping @Sendable (StoreTransaction) throws -> Result) {
        self.readOnly = readOnly
        self.body = body
    }
    
    // MARK: - Public
    @discardableResult
    public func execute(_ db: Database) throws -> Result {
        try body(StoreTransaction(db))
    }
    
    // MARK: - Private
}
