//
//  BrainStore.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation
import Storage

// The store the rest of the package holds: a database, the fence around the
// brain it belongs to, and the announcement that committed state moved.
//
// The fence is wider than the database on purpose. A brain is markdown under
// `cortex/` and a SQLite catalogue derived from it, and the two have to move
// together. A transaction cannot say that, since it knows only rows, so what
// can is a lock on a file beside them. SQLite already serializes concurrent
// writers to the database itself (WAL, plus a busy timeout); this covers the
// work database locking cannot see.
//
// The database knows nothing of the fence and the fence nothing of the
// database. Putting them together is this type's whole job, and it is the
// reason no caller has to remember to take the second one.
public final class BrainStore: StoreAccessible {
    // MARK: - Property
    // Beside the catalogue rather than being it: a lock on the database file
    // would be a lock SQLite also wants.
    private static let lockFile = ".write.lock"

    let driver: SQLiteStorage
    private let db: DB<SQLiteStorage.Transaction>
    private let lock: FileLock
    private let brainRoot: String

    // What the owner of this store does once committed state has changed. The
    // store does not know what a brain is — it knows when the answer to "what
    // is committed" moved, and says so; whoever caches those answers decides
    // what that costs them.
    private let didCommit: @Sendable (any StoreAccessible) async -> Void

    // MARK: - Initializer
    private init(
        driver: SQLiteStorage,
        db: DB<SQLiteStorage.Transaction>,
        lock: FileLock,
        brainRoot: String,
        didCommit: @escaping @Sendable (any StoreAccessible) async -> Void
    ) {
        self.driver = driver
        self.db = db
        self.lock = lock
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
            brainRoot: layout.brainRoot.path,
            didCommit: didCommit
        )
    }

    // The lifecycle scope: the schema moves forward and the body runs beside
    // it, under one fence. It is here rather than behind `run` because
    // migrating is not a transaction and must not happen to a caller who only
    // meant to read — init and update are the only two that ask.
    //
    // The body is handed a connection because what it does spans transactions:
    // planting notes and building the index each open their own, and they have
    // to land on the far side of the migration and the near side of the fence.
    public func bootstrap<T>(_ body: (StoreConnection) throws -> T) async throws -> T {
        do {
            return try await lock.exclusive {
                try driver.migrateSchema()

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
                return try await db.run(operation)
            }

            return try await exclusive { try await self.db.run(operation) }
        } catch let error as DBError {
            throw BrainStoreError(error, brainRoot: brainRoot)
        }
    }

    // The announcement is made in here, after the body and before the fence
    // comes down: outside it another process's committed values could be
    // clobbered by ours, and a cache warmed there would hold what the database
    // never settled on. A body that threw took nothing, so nothing is
    // announced.
    public func exclusive<T>(_ body: @Sendable () async throws -> T) async throws -> T {
        try await lock.exclusive {
            let result = try await body()

            await didCommit(self)

            return result
        }
    }
}
