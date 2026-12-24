//
//  SQLiteStorage.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit
import Storage

/// How this one database is put together and opened. It connects, migrates and opens transactions; a lock or a cache
/// around that belongs to whoever holds it.
public final class SQLiteStorage: DBDriver, DBStorable, @unchecked Sendable {
    // MARK: - Property
    static let migrator = Migrator([
        Migration1()
    ])
    
    private let databaseURL: URL
    
    private let stateLock = NSLock()
    private var cached: Connection?
    
    // MARK: - Initializer
    public init(databaseURL: URL) {
        self.databaseURL = databaseURL
    }
    
    // MARK: - Lifecycle
    public func connect() throws -> Connection {
        try stateLock.withLock {
            if let cached { return cached }
            
            guard FileManager.default.fileExists(atPath: databaseURL.path) else {
                throw DBError.databaseMissing(path: databaseURL.path)
            }
            
            let connection = try Connection(path: databaseURL.path)
            
            switch try connection.read(Self.migrator.status) {
            case .current:
                break
                
            case .pending:
                throw DBError.migrationPending
                
            case .superseded:
                throw DBError.migrationSuperseded
            }
            
            cached = connection
            
            return connection
        }
    }
    
    /// The schema is compared before the commit: DDL that says IF NOT EXISTS leaves a table that is already there as
    /// it is, so a diverged database would otherwise be recorded as migrated.
    public func migrate(connection: Connection) throws {
        try Self.migrator.migrate(connection) { db in
            let differences = try FetchSchemaDifferencesOperation().execute(db)
            
            guard differences.isEmpty else { throw DBError.schemaMismatch(differences) }
        }
    }
    
    /// Nothing to prepare: `connect` opens the file on first use, and a database that is behind has to refuse there
    /// rather than be migrated by whoever opened it first.
    public func initialize() throws { }
    
    public func reset() throws {
        try stateLock.withLock {
            cached = nil
            
            let fileManager = FileManager.default
            
            for suffix in ["", "-wal", "-shm"] {
                let url = URL(fileURLWithPath: databaseURL.path + suffix)
                
                if fileManager.fileExists(atPath: url.path) {
                    try fileManager.removeItem(at: url)
                }
            }
        }
    }
    
    public func open<T>(
        readOnly: Bool,
        _ body: @escaping @Sendable (Database) throws -> T
    ) async throws -> T {
        let connection = try connect()
        
        return readOnly
            ? try await connection.read(body)
            : try await connection.write(body)
    }
    
    // MARK: - Public
    /// Creates the file if it is missing and migrates it. The connection is kept only once the migration has gone
    /// through, so a later `connect` never hands out one that was refused.
    public func migrateSchema() throws {
        let directory = databaseURL.deletingLastPathComponent()
        
        guard FileManager.default.fileExists(atPath: directory.path) else {
            throw DBError.directoryMissing(path: directory.path)
        }
        
        let connection = try stateLock.withLock { try cached ?? Connection(path: databaseURL.path) }
        
        try migrate(connection: connection)
        
        stateLock.withLock { cached = connection }
    }
    
    /// Drops the kept connection, so the next access opens the file again.
    public func disconnect() {
        stateLock.withLock { cached = nil }
    }
    
    // MARK: - Private
}
