//
//  LearnedStore.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A store in which every reading finds the closed activity windows already learned from, so that no answer depends on
/// when that was last done.
struct LearnedStore: StoreAccessible {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    
    // MARK: - Initializer
    // MARK: - Public
    @discardableResult
    func run<T: StoreOperation>(_ operation: T) async throws -> T.Result {
        if operation.readOnly { try await learn() }
        
        return try await storage.run(operation)
    }
    
    func exclusive<T>(_ body: @Sendable () async throws -> T) async throws -> T {
        try await storage.exclusive(body)
    }
    
    func readNotes<T: Sendable>(_ body: @escaping @Sendable (StoreTransaction) throws -> T) async throws -> T {
        try await learn()
        
        return try await storage.readNotes(body)
    }
    
    // MARK: - Private
    private func learn() async throws {
        let learner = LinkLearner(brain)
        let now = Int(Date().timeIntervalSince1970)
        
        // Asked in a read first, since most readings find nothing to learn and need no writer's lock.
        guard try await storage.read({ db in try learner.isBehind(db, now: now) }) else { return }
        
        try await storage.write { db in try learner.learn(db, now: now) }
    }
}
