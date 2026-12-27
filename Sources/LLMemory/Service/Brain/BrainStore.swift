//
//  BrainStore.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation
import Storage

/// The store the rest of the package holds: a database, the fence around the
/// brain it belongs to, and the announcement that committed state moved.
///
/// The fence is wider than the database on purpose. A brain is markdown under
/// `cortex/` and a SQLite catalogue derived from it, and the two have to move
/// together. A transaction cannot say that, since it knows only rows, so what
/// can is a lock on a file beside them. SQLite already serializes concurrent
/// writers to the database itself (WAL, plus a busy timeout); this covers the
/// work database locking cannot see.
///
/// The database knows nothing of the fence and the fence nothing of the
/// database. Putting them together is this type's whole job, and it is the
/// reason no caller has to remember to take the second one.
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
    
    /// What the owner of this store does once committed state has changed. The
    /// store does not know what a brain is — it knows when the answer to "what
    /// is committed" moved, and says so; whoever caches those answers decides
    /// what that costs them.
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
    
    /// The lifecycle scope: the schema moves forward and the body runs beside
    /// it, under one fence. It is here rather than behind `run` because
    /// migrating is not a transaction and must not happen to a caller who only
    /// meant to read — init and update are the only two that ask.
    ///
    /// The body is handed a connection because what it does spans transactions:
    /// planting notes and building the index each open their own, and they have
    /// to land on the far side of the migration and the near side of the fence.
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
