//
//  SQLiteStorage.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit

/// How this one database is put together and opened. It connects, migrates and opens transactions; a lock or a cache
/// around that belongs to whoever holds it.
public final class SQLiteStorage: @unchecked Sendable {
    // MARK: - Property
    private let databaseURL: URL
    
    private let stateLock = NSLock()
    private var cached: Connection?
    
    // MARK: - Initializer
    public init(databaseURL: URL) {
        self.databaseURL = databaseURL
    }
    
    // MARK: - Public
    public func connect() throws -> Connection {
        try stateLock.withLock {
            if let cached { return cached }
            
            guard FileManager.default.fileExists(atPath: databaseURL.path) else {
                throw DBError.databaseMissing(path: databaseURL.path)
            }
            
            let connection = try Connection(path: databaseURL.path)
            
            try connection.read(requireCurrent)
            
            cached = connection
            
            return connection
        }
    }
    
    /// Runs one operation in a transaction of its own.
    @discardableResult
    public func run<T: StoreOperation>(_ operation: T) async throws -> T.Result {
        let connection = try connect()
        // Another process may have migrated the database since it was connected, while this one waited for the lock.
        let work: @Sendable (Database) throws -> T.Result = { [requireCurrent] db in
            try requireCurrent(db)
            
            return try operation.execute(db)
        }
        
        return operation.readOnly
            ? try await connection.read(work)
            : try await connection.write(work)
    }
    
    /// Creates the file if it is missing and migrates it. The connection is kept only once the migration has gone
    /// through, so a later `connect` never hands out one that was refused.
    public func migrateSchema() throws {
        let directory = databaseURL.deletingLastPathComponent()
        
        guard FileManager.default.fileExists(atPath: directory.path) else {
            throw DBError.directoryMissing(path: directory.path)
        }
        
        let connection = try stateLock.withLock { try cached ?? Connection(path: databaseURL.path) }
        
        try migrate(connection)
        
        stateLock.withLock { cached = connection }
    }
    
    /// Drops the kept connection, so the next access opens the file again.
    public func disconnect() {
        stateLock.withLock { cached = nil }
    }
    
    // MARK: - Private
    /// The schema is compared before the commit, so a database that diverged from it is not recorded as migrated.
    private func migrate(_ connection: Connection) throws {
        do {
            try Migrator.store.migrate(connection) { db in
                let differences = try FetchSchemaDifferencesOperation().execute(db)
                
                guard differences.isEmpty else { throw DBError.schemaMismatch(differences) }
            }
        } catch is MigrationError {
            throw DBError.migrationSuperseded
        }
    }
    
    private func requireCurrent(_ db: Database) throws {
        switch try Migrator.store.status(db) {
        case .current:
            break
        
        case .pending:
            throw DBError.migrationPending
        
        case .superseded:
            throw DBError.migrationSuperseded
        }
    }
}
