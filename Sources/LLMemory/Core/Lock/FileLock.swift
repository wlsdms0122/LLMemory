//
//  FileLock.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation

@_silgen_name("flock") private func c_flock(_ fd: Int32, _ op: Int32) -> Int32

// Exclusive use of whatever one file stands for, across processes.
//
// An advisory lock (flock(2)) on a file of its own, which is what lets the
// exclusion cover work no single resource can express: files written beside a
// database, a schema moving forward, an index rebuilt from both. What the file
// stands for is the caller's to decide.
final class FileLock: @unchecked Sendable {
    // MARK: - Property
    private let url: URL

    // flock cannot separate two tasks of one process, since they share the
    // descriptor, so an in-process gate is what makes the depth count sound.
    // It is taken first, and every holder passes through it.
    private let gate = AsyncLock()
    private let mutex = NSLock()

    private var descriptor: Int32 = -1
    private var depth = 0

    // MARK: - Initializer
    init(url: URL) {
        self.url = url
    }

    deinit {
        if descriptor >= 0 {
            _ = Darwin.close(descriptor)
        }
    }

    // MARK: - Public
    // Holds the lock for the duration. Re-entrant: work composed inside a
    // scope that already holds it joins it rather than deadlocking on itself,
    // which is what lets a caller wrap a body that locks again.
    func exclusive<T>(_ body: () async throws -> T) async throws -> T {
        await gate.acquire()

        defer { gate.release() }

        try acquire()

        defer { release() }

        return try await body()
    }

    // MARK: - Private
    private func acquire() throws {
        mutex.lock()

        defer { mutex.unlock() }

        if descriptor < 0 {
            let opened = Darwin.open(url.path, O_WRONLY | O_CREAT, 0o644)

            guard opened >= 0 else {
                throw FileLockError.failed(errno: errno)
            }

            descriptor = opened
        }

        if depth == 0 {
            guard c_flock(descriptor, LOCK_EX) == 0 else {
                throw FileLockError.failed(errno: errno)
            }
        }

        depth += 1
    }

    private func release() {
        mutex.lock()

        defer { mutex.unlock() }

        depth -= 1

        if depth == 0, descriptor >= 0 {
            _ = c_flock(descriptor, LOCK_UN)
        }
    }
}
