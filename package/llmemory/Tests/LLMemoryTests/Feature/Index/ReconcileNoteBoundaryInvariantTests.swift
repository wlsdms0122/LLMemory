//
//  ReconcileNoteBoundaryInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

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
        // Given: files are read in path order, so `anchor` is read before the refused `harbor`.
        for id in ["anchor", "harbor"] {
            try home.writeNoteFile(id: id, body: "words\n")
        }
        
        try home.write { database in
            try database.execute(sql: """
                CREATE TEMP TRIGGER refuse_harbor BEFORE INSERT ON tags
                WHEN NEW.note_id = 'harbor'
                BEGIN SELECT RAISE(ABORT, 'refused'); END
                """)
        }
        
        // When
        #expect(throws: (any Error).self) {
            try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        }
        
        // Then
        let ids = try home.read { database in try FetchNoteIdsOperation().execute(database) }
        
        #expect(ids.isEmpty, "part of a failed reading was kept: \(ids)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
