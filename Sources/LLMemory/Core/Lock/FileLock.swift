//
//  FileLock.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation

@_silgen_name("flock") private func c_flock(_ fd: Int32, _ op: Int32) -> Int32

/// Exclusive use of whatever one file stands for, across processes.
///
/// An advisory lock (flock(2)) on a file of its own, which is what lets the exclusion cover work no single resource can
/// express: files written beside a database, a schema moving forward, an index rebuilt from both. What the file stands
/// for is the caller's to decide.
final class FileLock: @unchecked Sendable {
    // MARK: - Property
    private let url: URL
    
    // flock cannot separate two tasks of one process, since they share the descriptor. This does, and whoever holds it
    // is alone with the descriptor.
    private let gate = AsyncLock()
    private var descriptor: Int32 = -1
    
    /// Whether this process holds the lock.
    var isHeld: Bool { gate.isHeld }
    
    // MARK: - Initializer
    init(url: URL) {
        self.url = url
    }
    
    // MARK: - Public
    /// Holds the lock while the body runs. A body that takes it again waits for itself.
    func exclusive<T>(_ body: () async throws -> T) async throws -> T {
        await gate.acquire()
        
        defer { gate.release() }
        
        try acquire()
        
        defer { _ = c_flock(descriptor, LOCK_UN) }
        
        return try await body()
    }
    
    // MARK: - Private
    private func acquire() throws {
        if descriptor < 0 {
            let opened = Darwin.open(url.path, O_WRONLY | O_CREAT, 0o644)
            
            guard opened >= 0 else { throw FileLockError.failed(errno: errno) }
            
            descriptor = opened
        }
        
        guard c_flock(descriptor, LOCK_EX) == 0 else { throw FileLockError.failed(errno: errno) }
    }
    
    deinit {
        if descriptor >= 0 { _ = Darwin.close(descriptor) }
    }
}
