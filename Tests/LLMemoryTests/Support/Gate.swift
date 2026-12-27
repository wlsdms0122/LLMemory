//
//  Gate.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Foundation

/// A one-shot signal between tasks. A `wait()` after `open()` returns at once, so a task may open the gate before the
/// other side reaches its wait.
///
/// `wait()` suspends instead of blocking. A test holds a cross-process lock in one task while another contends for it,
/// and a blocking wait would take the thread the contender needs.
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
