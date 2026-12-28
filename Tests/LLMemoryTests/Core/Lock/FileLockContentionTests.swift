//
//  FileLockContentionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/9/26.
//

import Foundation
@testable import LLMemory
import Testing

/// Two locks over one file open separate descriptors, so flock(2) contends
/// between them exactly as it does between two processes. That is the
/// cross-process exclusion, verified deterministically.
@Suite("FileLockContention Tests", .serialized)
struct FileLockContentionTests {
    private final class Recorder: @unchecked Sendable {
        // MARK: - Property
        private let lock = NSLock()
        private var order: [String] = []
        
        // MARK: - Initializer
        // MARK: - Public
        func mark(_ label: String) {
            lock.lock()
            order.append(label)
            lock.unlock()
        }
        
        func snapshot() -> [String] {
            lock.lock()
            
            defer { lock.unlock() }
            
            return order
        }
        
        // MARK: - Private
    }
    
    // MARK: - Property
    private let url: URL
    
    // MARK: - Initializer
    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("llmemory-test-lock-\(UUID().uuidString)")
    }
    
    // MARK: - Test
    @Test("a second lock's exclusive scope waits for the first to release")
    func exclusiveScopesAreMutuallyExclusive() async throws {
        // Given two locks over the same file, as two processes would hold.
        let order = Recorder()
        let entered = Gate()
        let release = Gate()
        
        // When one holds its scope open while the other tries to enter.
        let holder = Task.detached { [url] in
            try await FileLock(url: url).exclusive {
                order.mark("holder-in")
                entered.open()
                await release.wait()
                order.mark("holder-out")
            }
        }
        
        await entered.wait()
        
        let rival = Task.detached { [url] in
            try await FileLock(url: url).exclusive {
                order.mark("rival-in")
            }
        }
        
        // Give the rival a real chance to (wrongly) slip in before the release.
        try await Task.sleep(for: .milliseconds(200))
        
        release.open()
        
        try await holder.value
        try await rival.value
        
        // Then the rival entered only after the holder left.
        let observed = order.snapshot()
        
        #expect(observed == ["holder-in", "holder-out", "rival-in"], "exclusive scopes overlapped: \(observed)")
    }
    
    @Test("a lock whose file cannot be created fails instead of waiting")
    func anUncreatableLockFileFails() async throws {
        // Given
        let unreachable = url.appendingPathComponent("no-such-directory/lock")
        
        // When
        
        // Then
        await #expect(throws: FileLockError.self) {
            try await FileLock(url: unreachable).exclusive { }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
