//
//  Session.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// The state binding for one brain home — paths, store and warmed parameter
/// caches share a lifetime here. Constructed once at the composition root
/// (`Brain`); everything below receives what it needs explicitly.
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
    /// Binds a brain that already exists. A home whose database is missing or
    /// whose migrations are pending refuses here rather than being carried
    /// forward — moving a brain's schema is `Bootstrapper`'s, and it happens only
    /// where someone asked for it.
    public static func open(home: String) async throws -> Session {
        let context = BrainContext(home: home)
        let store = try await BrainStore.open(
            SQLiteStorage(databaseURL: context.layout.db),
            layout: context.layout,
            // The store does not know what a brain is — it reports that the
            // answer to "what is committed" moved, and the caches follow.
            didCommit: { store in await context.reloadCommitted(store) }
        )
        
        await context.reloadCommitted(store)
        
        return Session(home: context.home, store: store, context: context)
    }
    
    /// Re-warms the parameter caches from the database — required after the
    /// database first comes into existence or migrates (init/update), since
    /// opening may have warmed against a database that was not there yet.
    public func rewarm() async {
        await context.reloadCommitted(store)
    }
    
    // MARK: - Private
}
