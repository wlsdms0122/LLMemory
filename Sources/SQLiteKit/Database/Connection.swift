//
//  Connection.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import Dispatch
import SQLite3

/// One open database. Everything done to it runs inside a transaction, one at a time.
public final class Connection: @unchecked Sendable {
    // MARK: - Property
    private let database: Database
    private let queue = DispatchQueue(label: "sqlite.connection")
    
    // MARK: - Initializer
    /// Opens the file, creating it when it is missing.
    public init(path: String) throws {
        database = try Database(path: path)
        
        try database.execute(sql: "PRAGMA journal_mode = WAL")
        try database.execute(sql: "PRAGMA synchronous = NORMAL")
        try database.execute(sql: "PRAGMA foreign_keys = ON")
    }
    
    /// Opens a database that lives in memory and ends with the connection.
    public init() throws {
        database = try Database(path: ":memory:")
        
        try database.execute(sql: "PRAGMA foreign_keys = ON")
    }
    
    // MARK: - Public
    /// A write issued from inside the body is refused by SQLite.
    public func read<T>(_ body: (Database) throws -> T) throws -> T {
        try queue.sync { try readTransaction(body) }
    }
    
    /// The body commits whole, or rolls back whole when it throws.
    public func write<T>(_ body: (Database) throws -> T) throws -> T {
        try queue.sync { try writeTransaction(body) }
    }
    
    public func read<T>(_ body: @escaping @Sendable (Database) throws -> T) async throws -> T {
        try await perform { try self.readTransaction(body) }
    }
    
    public func write<T>(_ body: @escaping @Sendable (Database) throws -> T) async throws -> T {
        try await perform { try self.writeTransaction(body) }
    }
    
    /// A write that may leave foreign keys broken on the way, as rebuilding a table does. They are checked before
    /// the commit.
    public func migrate<T>(_ body: (Database) throws -> T) throws -> T {
        try queue.sync {
            // SQLite ignores this pragma inside a transaction.
            try database.execute(sql: "PRAGMA foreign_keys = OFF")
            
            defer { try? database.execute(sql: "PRAGMA foreign_keys = ON") }
            
            return try writeTransaction { database in
                let result = try body(database)
                
                if let violation = try Row.fetchOne(database, sql: "PRAGMA foreign_key_check") {
                    throw DatabaseError(
                        code: SQLITE_CONSTRAINT,
                        message: "FOREIGN KEY constraint failed in \(violation["table"] as String)"
                    )
                }
                
                return result
            }
        }
    }
    
    // MARK: - Private
    private func perform<T>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try work() })
            }
        }
    }
    
    private func readTransaction<T>(_ body: (Database) throws -> T) throws -> T {
        try database.execute(sql: "PRAGMA query_only = ON")
        
        defer { try? database.execute(sql: "PRAGMA query_only = OFF") }
        
        return try transaction("BEGIN DEFERRED", body)
    }
    
    /// Taking the write lock up front lets the busy timeout wait for it. A transaction that starts as a read and
    /// turns into a write is refused without waiting when another connection wrote in between.
    private func writeTransaction<T>(_ body: (Database) throws -> T) throws -> T {
        try transaction("BEGIN IMMEDIATE", body)
    }
    
    private func transaction<T>(_ begin: String, _ body: (Database) throws -> T) throws -> T {
        try database.execute(sql: begin)
        
        do {
            let result = try body(database)
            try database.execute(sql: "COMMIT")
            
            return result
        } catch {
            // Some failures have already rolled the transaction back.
            if database.isInsideTransaction {
                try? database.execute(sql: "ROLLBACK")
            }
            
            throw error
        }
    }
}
