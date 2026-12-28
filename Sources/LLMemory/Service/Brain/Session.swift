//
//  Session.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// The state bound to one brain home. Paths, store and warmed parameter caches share this lifetime. The composition
/// root (`Brain`) constructs it once and passes what is needed down explicitly.
public final class Session {
    // MARK: - Property
    public let home: URL
    public let store: BrainStore
    let context: BrainContext
    
    // MARK: - Initializer
    private init(home: URL, store: BrainStore, context: BrainContext) {
        self.home = home
        self.store = store
        self.context = context
    }
    
    // MARK: - Public
    /// Binds a brain that already exists. A missing database or a pending migration is refused and never migrated here.
    /// Changing the schema belongs to `Bootstrapper`, only when someone asks for it.
    public static func open(home: String) async throws -> Session {
        let context = BrainContext(home: home)
        let store = try await BrainStore.open(
            SQLiteStorage(databaseURL: context.layout.db),
            layout: context.layout,
            // The store does not know what a brain is. It only reports that what is committed has changed, so the
            // caches can reload.
            didCommit: { store in await context.reloadCommitted(store) }
        )
        
        await context.reloadCommitted(store)
        
        return Session(home: context.home, store: store, context: context)
    }
    
    /// Reloads the parameter caches from the database. Required after init or update creates or migrates it, because
    /// the caches may have been warmed before the database was there.
    public func rewarm() async {
        await context.reloadCommitted(store)
    }
    
    // MARK: - Private
}
