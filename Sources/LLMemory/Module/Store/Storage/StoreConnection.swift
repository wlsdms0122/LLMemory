//
//  StoreConnection.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// The connection of a scope that spans transactions, for work that has to open several of its own in a row.
public struct StoreConnection: Sendable {
    // MARK: - Property
    private let connection: Connection
    
    // MARK: - Initializer
    init(_ connection: Connection) {
        self.connection = connection
    }
    
    // MARK: - Public
    func read<T>(_ body: (StoreTransaction) throws -> T) throws -> T {
        try connection.read { db in try body(StoreTransaction(db)) }
    }
    
    func write<T>(_ body: (StoreTransaction) throws -> T) throws -> T {
        try connection.write { db in try body(StoreTransaction(db)) }
    }
    
    // MARK: - Private
}
