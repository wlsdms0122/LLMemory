//
//  Bootstrapper.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// Brings a brain to where this build can open it: migrates the store, lets the caller write to the cortex, and indexes
/// what is there. It runs before the migration gate can pass, so it goes through the store's bootstrap and not `run`.
struct Bootstrapper {
    // MARK: - Property
    private let session: Session
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init(session: Session) {
        self.session = session
    }
    
    // MARK: - Public
    /// `beforeIndexing` runs after the migration, so that one that fails leaves the files as they were, and before the
    /// build, so that what it writes is indexed by the same pass. What its scope says the catalog knows is from before
    /// this run.
    @discardableResult
    func bootstrap(
        beforeIndexing: (BootstrapScope) throws -> Void = { _ in }
    ) async throws -> Indexer.BuildResult {
        let context = session.context
        
        return try await session.store.bootstrap { connection in
            // Opening may have warmed the caches against a database that was not there yet.
            try connection.read { db in try context.loadCommitted(db) }
            
            try beforeIndexing(BootstrapScope(connection: connection, context: context))
            
            return try indexer.buildLocked(connection, context, rebuild: false)
        }
    }
    
    // MARK: - Private
}
