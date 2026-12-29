//
//  StoreOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLiteKit

/// A reusable bundle of queries over an open transaction. An operation carries no commit boundary. The store opens one
/// around it when it runs alone and lends its own when it is composed into a larger operation.
public protocol StoreOperation: Sendable {
    /// What the operation takes, or `Never` when it takes nothing.
    associatedtype Parameter
    associatedtype Result
    
    /// Whether the operation only reads, so it can run without the write lock. It is a value and not a type, so it goes
    /// with an operation handed on through a generic parameter.
    var readOnly: Bool { get }
    
    @discardableResult
    func execute(_ db: Database) throws -> Result
}

public extension StoreOperation {
    /// A read runs correctly in a transaction that may write, and a write does not run in one that may not.
    var readOnly: Bool { false }
}
