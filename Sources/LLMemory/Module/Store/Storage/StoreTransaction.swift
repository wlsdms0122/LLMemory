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
    fileprivate let database: Database
    
    // MARK: - Initializer
    init(_ database: Database) {
        self.database = database
    }
    
    // MARK: - Public
    /// A boundary inside this transaction that rolls back alone.
    func savepoint<T>(_ body: () throws -> T) throws -> Result<T, any Error> {
        try database.savepoint(body)
    }
    
    // MARK: - Private
}

extension StoreOperation {
    @discardableResult
    func execute(_ transaction: StoreTransaction) throws -> Result {
        try execute(transaction.database)
    }
}
