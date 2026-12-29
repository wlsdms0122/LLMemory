//
//  NoteRenameTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Note Rename Tests", .serialized)
struct NoteRenameTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note keeps its use, flags, dismissals and history when it is renamed, and the history tells of it")
    func keepsWhatNoFileSays() throws {
        // Given
        home.createNote(id: "harbor")
        #expect(home.apply(["op": "flag", "id": "harbor", "kind": "reconsolidate", "reason": "why"]).status == "ok")
        #expect(home.apply(["op": "dismiss_candidate", "id": "harbor", "kind": "split", "reason": "fine"]).status == "ok")
        try home.write { database in
            try database.execute(sql: "UPDATE note_usage SET hit_count = 7, last_retrieved_at = 5")
        }
        
        var before = try kept(of: "harbor")
        
        // When
        let result = home.apply(["op": "migrate_note", "id": "harbor", "new_id": "quay"])
        
        // Then
        let after = try kept(of: "quay")
        let left = try kept(of: "harbor")
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(before.values.allSatisfy { rows in !rows.isEmpty }, "\(before)")
        
        before["note_events"]?.append("renamed")
        
        #expect(after == before)
        #expect(left.values.allSatisfy { rows in rows.isEmpty }, "\(left)")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func kept(of noteId: String) throws -> [String: [String]] {
        try home.read { database in
            try [
                "note_usage": "hit_count || ' ' || last_retrieved_at",
                "ripple_flags": "flag || ' ' || reason",
                "candidate_dismissals": "kind || ' ' || reason",
                "note_events": "kind"
            ]
                .reduce(into: [:]) { kept, entry in
                    kept[entry.key] = try String.fetchAll(
                        database,
                        sql: "SELECT \(entry.value) FROM \(entry.key) WHERE note_id = ? ORDER BY rowid",
                        arguments: [noteId]
                    )
                }
        }
    }
}
