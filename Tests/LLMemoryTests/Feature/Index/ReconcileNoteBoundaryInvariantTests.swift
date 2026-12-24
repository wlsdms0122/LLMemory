//
//  ReconcileNoteBoundaryInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Testing
import Foundation
import SQLite
@testable import LLMemory

// No file is refused for what it holds, so a note that cannot be written to the index is the index failing. A reading
// that stopped there would leave a brain that is what its files say for some notes and not for others.
@Suite("ReconcileNoteBoundaryInvariant Tests", .serialized)
struct ReconcileNoteBoundaryInvariantTests {
    // MARK: - Property
    private let home: MemoryHome

    private let indexer = Indexer()

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }

    // MARK: - Test
    @Test("a reading that fails partway through leaves nothing of itself behind")
    func aFailedUpsertRollsBackWhole() throws {
        // Given — two unindexed notes, and a tag insert that refuses one of them.
        // The catalog row is written before the tags, so a failure there is
        // a half-written note.
        try plant(id: "keeper")
        try plant(id: "doomed")
        try home.write { db in
            try db.execute(sql: """
                CREATE TEMP TRIGGER refuse_doomed BEFORE INSERT ON tags
                WHEN NEW.note_id = 'doomed'
                BEGIN SELECT RAISE(ABORT, 'refused'); END
                """)
        }

        // When
        #expect(throws: (any Error).self) {
            try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        }

        // Then
        let ids = try home.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM notes ORDER BY id")
        }

        #expect(ids.isEmpty, "part of a failed reading survived into the commit: \(ids)")
    }

    // MARK: - Private
    private func plant(id: String) throws {
        try """
            ---
            title: \(id)
            axis: flow
            priority: lazy
            tags: [flow]
            summary: \(id)
            ---

            body

            """
            .write(
                to: home.url.appendingPathComponent("cortex/\(id).md"),
                atomically: true,
                encoding: .utf8
            )
    }
}
