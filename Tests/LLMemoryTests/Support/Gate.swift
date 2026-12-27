//
//  Gate.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Foundation

/// A one-shot signal between tasks. Opening before anyone waits still lets the
/// next wait through, so a task may reach its signal before the test reaches
/// the matching wait.
///
/// Waiting suspends rather than blocking. That is what lets a test hold a
/// cross-process lock open in one task while another contends for it. A
/// blocking wait would take the thread that contender needs.
final class Gate: @unchecked Sendable {
    // MARK: - Property
    private let lock = NSLock()
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var opened = false
    
    /// Whether it has been opened, for a test asserting that something has
    /// *not* happened yet.
    var isOpen: Bool {
        lock.lock()
        
        defer { lock.unlock() }
        
        return opened
    }
    
    // MARK: - Initializer
    // MARK: - Public
    func open() {
        lock.lock()
        
        let resumed = waiters
        waiters = []
        opened = true
        
        lock.unlock()
        
        resumed.forEach { continuation in continuation.resume() }
    }
    
    func wait() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            
            guard !opened else {
                lock.unlock()
                continuation.resume()
                
                return
            }
            
            waiters.append(continuation)
            
            lock.unlock()
        }
    }
    
    // MARK: - Private
}
