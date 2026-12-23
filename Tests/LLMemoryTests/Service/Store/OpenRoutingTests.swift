//
//  OpenRoutingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Testing
import Foundation
import SQLite
@testable import LLMemory

// `run` is the one path an operation reaches the database through, so what it
// does with the operation's `readOnly` is the whole gating contract: a write
// waits for the cross-process fence, a read never asks for it. Two stores over
// one brain contend exactly as two CLI processes do.
@Suite("OpenRouting Tests", .serialized)
struct OpenRoutingTests {
    // MARK: - Property
    private let home: MemoryHome
    private let rival: BrainStore

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        // A store of its own over the same brain, with its own connection and
        // its own descriptor. That is what makes the fence contend rather than
        // nest.
        rival = try await BrainStore.open(
            SQLiteStorage(
                databaseURL: home.layout.db,
                migrations: Session.migrations
            ),
            dataDirectory: home.layout.dataDirectory
        )
    }

    // MARK: - Test
    @Test("a read operation runs while another store holds the fence")
    func readsDoNotWaitForTheFence() async throws {
        // Given the fence held elsewhere.
        let release = Gate()
        let holder = await holdFence(until: release)

        // When the rival runs a read while the holder is still inside.
        let landed = Gate()

        Task.detached {
            _ = try await rival.run(CountEagerNotesOperation())

            landed.open()
        }

        // Then it came back without the holder ever leaving. Bounded on
        // purpose: a read that took the fence would wait for a holder that is
        // waiting for this assertion, and an unbounded wait turns that into a
        // hung suite instead of a failure.
        try await Task.sleep(for: .milliseconds(500))

        #expect(landed.isOpen, "the read waited on a fence it has no business taking")

        release.open()

        try await holder.value
    }

    @Test("a write operation waits for the fence another store holds")
    func writesWaitForTheFence() async throws {
        // Given
        let release = Gate()
        let holder = await holdFence(until: release)

        // When the rival writes while the holder is still inside.
        let landed = Gate()
        let writer = Task.detached {
            try await self.rival.run(
                RecordEventOperation(kind: .consolidation, payload: EventPayload([:]), ts: self.home.now)
            )

            landed.open()
        }

        try await Task.sleep(for: .milliseconds(500))

        // Then it is still waiting, and only lands once the holder leaves.
        #expect(!landed.isOpen, "the write slipped past a fence another store was holding")

        release.open()

        try await writer.value
        try await holder.value

        #expect(landed.isOpen, "the write never acquired the fence")
    }

    // MARK: - Private
    // Takes the brain's fence in a task of its own and stays there until
    // released: the other process, standing still.
    // It returns only once the fence is actually held, so what the test does
    // next is contending rather than racing the holder to the lock.
    private func holdFence(until release: Gate) async -> Task<Void, any Error> {
        let held = Gate()
        let directory = home.layout.dataDirectory
        let holder = Task.detached {
            try await FileLock(url: directory.appendingPathComponent(".write.lock")).exclusive {
                held.open()

                await release.wait()
            }
        }

        await held.wait()

        return holder
    }
}
