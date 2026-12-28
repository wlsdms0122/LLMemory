//
//  StoreTransaction.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// An open transaction as the work above the store holds one: operations run in it, SQL does not.
public struct StoreTransaction {
    // MARK: - Property
    private let database: Database
    
    // MARK: - Initializer
    init(_ database: Database) {
        self.database = database
    }
    
    // MARK: - Public
    @discardableResult
    func run<Operation: StoreOperation>(_ operation: Operation) throws -> Operation.Result {
        try operation.execute(database)
    }
    
    /// A boundary inside this transaction that rolls back alone.
    func savepoint<T>(_ body: () throws -> T) throws -> Result<T, any Error> {
        try database.savepoint(body)
    }
    
    // MARK: - Private
}
