//
//  SecondaryHome.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory

// A second state root, for the tests whose subject is running two sessions in one process.
// It deliberately does not take MemoryHome's exclusion lock: coexistence is exactly the thing
// that lock forbids everyone else from doing, and a test that verifies it has to be allowed to.
// A brain of its own — nothing about it reaches the fixture that made it.
final class SecondaryHome: BrainHome {
    // MARK: - Property
    let url: URL
    let now: Int
    let session: Session
    
    // MARK: - Initializer
    init(prefix: String = "llmemory-test-secondary") async throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)")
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
    }
    
    deinit {
        try? FileManager.default.removeItem(at: url)
    }
    
    // MARK: - Public
    // MARK: - Private
}
