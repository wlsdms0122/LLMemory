//
//  BrainStore.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation
import Storage

/// A database, the lock file that fences its brain, and the `didCommit` announcement. A brain is markdown under
/// `cortex/` and a SQLite catalogue derived from it, and the two must move together. A transaction covers only rows.
/// SQLite already serializes writers to the database (WAL and a busy timeout), so the lock is for the work database
/// locking cannot see.
public final class BrainStore: StoreAccessible {
    // MARK: - Property
    /// Beside the catalogue rather than being it: a lock on the database file
    /// would be a lock SQLite also wants.
    private static let lockFile = ".write.lock"
    
    let driver: SQLiteStorage
    private let db: DB<SQLiteStorage.Transaction>
    private let lock: FileLock
    private let journal: RequestJournal
    private let brainRoot: String
    
    /// Called after a body succeeds in `bootstrap` or `exclusive`, while the lock is still held. Whoever caches
    /// committed state decides here what a possible change costs them.
    private let didCommit: @Sendable (any StoreAccessible) async -> Void
    
    // MARK: - Initializer
    private init(
        driver: SQLiteStorage,
        db: DB<SQLiteStorage.Transaction>,
        lock: FileLock,
        journal: RequestJournal,
        brainRoot: String,
        didCommit: @escaping @Sendable (any StoreAccessible) async -> Void
    ) {
        self.driver = driver
        self.db = db
        self.lock = lock
        self.journal = journal
        self.brainRoot = brainRoot
        self.didCommit = didCommit
    }
    
    // MARK: - Public
    static func open(
        _ driver: SQLiteStorage,
        layout: BrainLayout,
        didCommit: @escaping @Sendable (any StoreAccessible) async -> Void = { _ in }
    ) async throws -> BrainStore {
        BrainStore(
            driver: driver,
            db: try await DB.connect(driver),
            lock: FileLock(url: layout.dataDirectory.appendingPathComponent(Self.lockFile)),
            journal: layout.journal,
            brainRoot: layout.brainRoot.path,
            didCommit: didCommit
        )
    }
    
    /// Migrates the schema and runs the body under one lock. This is not part of `run` because migrating is not a
    /// transaction and must not happen to a caller who only meant to read. The body gets a connection because its work
    /// spans several transactions, all of which must run after the migration and inside the lock.
    public func bootstrap<T>(_ body: (StoreConnection) throws -> T) async throws -> T {
        do {
            return try await lock.exclusive {
                try driver.migrateSchema()
                try settle()
                
                let result = try body(StoreConnection(try driver.connect()))
                
                await didCommit(self)
                
                return result
            }
        } catch let error as DBError {
            throw BrainStoreError(error, brainRoot: brainRoot)
        }
    }
    
    @discardableResult
    public func run<T: StoreOperation>(_ operation: T) async throws -> T.Result {
        do {
            guard !operation.readOnly else {
                // Its writer ended before it did, or is another process still at it. One of this process settles it.
                if journal.isPresent, !lock.isHeld { try await exclusive { } }
                
                return try await db.run(operation)
            }
            
            return try await exclusive { try await self.db.run(operation) }
        } catch let error as DBError {
            throw BrainStoreError(error, brainRoot: brainRoot)
        }
    }
    
    public func readNotes<T: Sendable>(_ body: @escaping @Sendable (StoreTransaction) throws -> T) async throws -> T {
        do {
            while true {
                let result: T? = try await lock.shared {
                    // No request is running, so the one that began it was cut short.
                    guard !journal.isPresent else { return nil }
                    
                    return try await db.run(Perform(readOnly: true, body))
                }
                
                if let result { return result }
                
                try await exclusive { }
            }
        } catch let error as DBError {
            throw BrainStoreError(error, brainRoot: brainRoot)
        }
    }
    
    /// The announcement is made in here, after the body and before the fence
    /// comes down: outside it another process's committed values could be
    /// clobbered by ours, and a cache warmed there would hold what the database
    /// never settled on. A body that threw took nothing, so nothing is
    /// announced.
    public func exclusive<T>(_ body: @Sendable () async throws -> T) async throws -> T {
        try await lock.exclusive {
            // What a process that ended in here left.
            try settle()
            
            let result: T
            
            do {
                result = try await body()
            } catch {
                try settle()
                
                throw error
            }
            
            // The body was kept, so what cannot be settled now is nothing it has to answer for. The next one in here
            // settles it.
            try? settle()
            
            await didCommit(self)
            
            return result
        }
    }
    
    // MARK: - Private
    /// Ends the journal of a request, with its files as they were unless its transaction was committed.
    private func settle() throws {
        guard journal.isPresent else { return }
        
        let kept = try StoreConnection(driver.connect()).read { db in
            try FetchMetaValueOperation(key: JournalKey.id).execute(db)
        }
        
        try journal.settle(kept: kept)
    }
}
