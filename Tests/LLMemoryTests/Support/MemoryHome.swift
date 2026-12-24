//
//  MemoryHome.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLiteKit
@testable import LLMemory

/// A brain of its own in a temporary folder, which goes with the test.
final class MemoryHome: @unchecked Sendable {
    // MARK: - Property
    let url: URL
    /// One reading of the clock, so that all a test writes has one time.
    let now: Int
    let session: Session
    
    var layout: BrainLayout { session.context.layout }
    
    var genes: Genes { session.context.genes }
    
    var config: Config { session.context.config }
    
    var store: BrainStore { session.store }
    
    var storage: SQLiteStorage { session.store.driver }
    
    var brain: BrainContext { session.context }
    
    // MARK: - Initializer
    init() async throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("llmemory-test-\(UUID().uuidString)")
        now = Int(Date().timeIntervalSince1970)
        
        let fileManager = FileManager.default
        
        try fileManager.createDirectory(
            at: url.appendingPathComponent("data"),
            withIntermediateDirectories: true
        )
        try fileManager.createDirectory(
            at: url.appendingPathComponent("cortex"),
            withIntermediateDirectories: true
        )
        
        session = try await Session.open(home: url.path)
        
        try await Bootstrapper(session: session).bootstrap()
    }
    
    // MARK: - Public
    func database() throws -> Connection {
        try storage.connect()
    }
    
    func connection() throws -> StoreConnection {
        StoreConnection(try database())
    }
    
    func read<T>(_ body: (Database) throws -> T) throws -> T {
        try database().read(body)
    }
    
    func readScope<T>(_ body: (StoreTransaction) throws -> T) throws -> T {
        try connection().read(body)
    }
    
    func verify(level: IntegrityLevel) throws -> (ok: Bool, msgs: [String]) {
        try readScope { db in try IndexVerifier().verify(db, brain, level: level) }
    }
    
    /// The caches are read again on the way out, as the store has them read after a write of its own.
    func write<T>(_ body: (Database) throws -> T) throws -> T {
        try database().write { database in
            let result = try body(database)
            
            try brain.loadCommitted(StoreTransaction(database))
            
            return result
        }
    }
    
    func bootstrapScope() throws -> BootstrapScope {
        BootstrapScope(connection: StoreConnection(try session.store.driver.connect()), context: session.context)
    }
    
    // MARK: - Private
    
    deinit {
        try? FileManager.default.removeItem(at: url)
        
        session.store.driver.disconnect()
    }
}
