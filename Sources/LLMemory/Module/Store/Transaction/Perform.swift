//
//  Perform.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// An operation whose work is a closure rather than a type.
///
/// Naming a type per query bundle is what makes the vocabulary reusable, and
/// most work earns it. A body that only orchestrates other operations for one
/// caller does not — there is nothing to reuse, and a type per call site would
/// be a name that exists to be spelled once.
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
}
