//
//  StoreAccessible.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import Storage

/// A brain's store, as the services above it use it. `run` is one operation in one database transaction. `exclusive`
/// fences the whole brain, for work spanning the catalogue and the notes beside it, which a transaction cannot cover. A
/// write inside `run` takes that fence too.
public protocol StoreAccessible: Sendable {
    @discardableResult
    func run<T: StoreOperation>(_ operation: T) async throws -> T.Result
    
    func exclusive<T>(_ body: @Sendable () async throws -> T) async throws -> T
    
    /// A read that opens notes' files too, and finds rows and files of one state. No request starts until it is done, so
    /// it is for one that is short.
    func readNotes<T: Sendable>(_ body: @escaping @Sendable (StoreTransaction) throws -> T) async throws -> T
}

public extension StoreAccessible {
    /// Runs domain work as one operation, with `body` calling operations on the transaction it is handed. Throwing
    /// rolls the whole body back. It goes through `run`, so it gets what any other operation gets.
    @discardableResult
    func write<T: Sendable>(_ body: @escaping @Sendable (StoreTransaction) throws -> T) async throws -> T {
        try await run(Perform(body))
    }
    
    @discardableResult
    func read<T: Sendable>(_ body: @escaping @Sendable (StoreTransaction) throws -> T) async throws -> T {
        try await run(Perform(readOnly: true, body))
    }
}
