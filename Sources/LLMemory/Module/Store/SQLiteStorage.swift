//
//  SQLiteStorage.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLite
import Storage

// How this one database is put together and opened. No lock, no cache and no
// announcement: a driver connects, migrates and opens transactions, and
// whatever else a particular corpus needs around that belongs to the store
// that holds it.
public final class SQLiteStorage: DBDriver, DBStorable, @unchecked Sendable {
    // MARK: - Property
    private let databaseURL: URL
    private let migrations: [any StoreMigration]

    private let stateLock = NSLock()
    private var cached: Connection?

    private var brainRootPath: String {
        databaseURL.deletingLastPathComponent()
            .deletingLastPathComponent()
            .path
    }

    // MARK: - Initializer
    public init(databaseURL: URL, migrations: [any StoreMigration]) {
        self.databaseURL = databaseURL
        self.migrations = migrations
    }

    // MARK: - Lifecycle
    public func connect() throws -> Connection {
        stateLock.lock()

        defer { stateLock.unlock() }

        if let cached {
            return cached
        }

        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            throw DBError.notInitialized(brainRootPath)
        }

        let connection = try Connection(path: databaseURL.path)
        let migrator = SchemaMigrator(migrations)

        try connection.read { db in
            if try migrator.isSuperseded(db) {
                throw DBError.superseded(brainRoot: brainRootPath)
            }

            if try migrator.isPending(db) {
                throw DBError.pendingMigrations(brainRoot: brainRootPath)
            }
        }

        cached = connection

        return connection
    }

    // The shape is checked before the commit: DDL that says IF NOT EXISTS never alters a table that is already
    // there, so a diverged brain would otherwise be recorded as migrated and pass every later gate.
    public func migrate(connection: Connection) throws {
        try connection.migrate { db in
            try SchemaMigrator(migrations).migrate(db)
            
            let mismatches = try SchemaShape(migrations: migrations).check(db)
            
            guard mismatches.isEmpty else {
                throw DBError.schemaShapeMismatch(brainRoot: brainRootPath, mismatches: mismatches)
            }
        }
    }

    // Drops the cached connection so the next access reopens the file — the
    // in-process equivalent of a fresh CLI invocation (tests, home rebinding).
    public func disconnect() {
        stateLock.lock()

        defer { stateLock.unlock() }

        cached = nil
    }

    public func reset() throws {
        stateLock.lock()

        defer { stateLock.unlock() }

        cached = nil

        let fileManager = FileManager.default

        for suffix in ["", "-wal", "-shm"] {
            let url = URL(fileURLWithPath: databaseURL.path + suffix)

            if fileManager.fileExists(atPath: url.path) {
                try fileManager.removeItem(at: url)
            }
        }
    }

    // MARK: - Public
    // Nothing to do ahead of time: `connect` opens the file, checks the
    // migration state and caches the result on first use, so a store is as
    // ready as this database gets the moment it exists. What it is *not* is
    // migrated — carrying a brain's schema forward is `migrateSchema`, and it
    // happens only where a caller asked for it, so a stale brain refuses at
    // `open` instead of being moved by whoever opened it first.
    public func initialize() throws { }

    // Create the file if it is missing, migrate it, then cache. The order is
    // this database's answer: `connect` refuses while migrations are pending,
    // which is the very state this exists to leave.
    public func migrateSchema() throws {
        let dataDirectory = databaseURL.deletingLastPathComponent()

        guard FileManager.default.fileExists(atPath: dataDirectory.path) else {
            throw DBError.dataDirMissing(dataDirectory.path)
        }

        stateLock.lock()

        let connection: Connection
        let wasCached: Bool

        do {
            if let opened = cached {
                connection = opened
                wasCached = true
            } else {
                connection = try Connection(path: databaseURL.path)
                wasCached = false
            }

            stateLock.unlock()
        } catch {
            stateLock.unlock()
            throw error
        }

        try migrate(connection: connection)

        // Cache only a validated connection — caching before the migration/shape
        // gate would let later connects hand out an unverified one.
        if !wasCached {
            stateLock.lock()
            cached = connection
            stateLock.unlock()
        }
    }

    // A read gets a read connection, which is what `readOnly` was passed here
    // to buy. Whatever wider exclusion the caller needs is the caller's — this
    // opens a transaction and nothing else.
    public func open<T>(
        readOnly: Bool,
        _ body: @escaping @Sendable (Database) throws -> T
    ) async throws -> T {
        let connection = try connect()

        return readOnly
            ? try await connection.read(body)
            : try await connection.write(body)
    }

    // MARK: - Private
}
