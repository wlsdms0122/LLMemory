//
//  BrainLockContentionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/9/26.
//

import Testing
import Foundation
@testable import LLMemory

// Two locks over one brain's directory open separate descriptors, so flock(2)
// contends between them exactly as it does between two CLI processes. That is
// the cross-process write exclusion, verified deterministically.
@Suite("BrainLockContention Tests", .serialized)
struct BrainLockContentionTests {
    // MARK: - Property
    private let home: MemoryHome

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }

    // MARK: - Test
    @Test("a second lock's exclusive scope waits for the first to release")
    func exclusiveScopesAreMutuallyExclusive() async throws {
        // Given two locks over the same brain, as two processes would hold.
        let directory = home.layout.dataDirectory
        let order = Recorder()
        let entered = Gate()
        let release = Gate()

        // When one holds its scope open while the other tries to enter.
        let holder = Task.detached {
            try await BrainLock(dataDirectory: directory).exclusive {
                order.mark("holder-in")
                entered.open()
                await release.wait()
                order.mark("holder-out")
            }
        }

        await entered.wait()

        let rival = Task.detached {
            try await BrainLock(dataDirectory: directory).exclusive {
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

    // MARK: - Private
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
}
