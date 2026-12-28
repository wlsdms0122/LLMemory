//
//  LiveNoteGateInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("LiveNoteGateInvariant Tests", .serialized)
struct LiveNoteGateInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note in the trash comes back by the restore operation")
    func restoreBringsATrashedNoteBack() throws {
        // Given
        home.createNote(id: "harbor")
        home.apply(["op": "delete_note", "id": "harbor", "reason": "test"])
        
        #expect(try noteIds().isEmpty)
        
        // When
        let restored = home.apply(["op": "restore", "id": "harbor"])
        
        // Then
        #expect(restored.status == "ok", "\(restored.error)")
        #expect(try noteIds() == ["harbor"])
    }
    
    @Test("a file is read by its path exactly where a reading of every file reads it")
    func pathAndFullReadingTakeTheSameFiles() throws {
        // Given
        let paths = [
            "plain.md", "below/plain.md", "README.md", "below/_draft.md", "below/a.b.md", "below/words.txt",
            ".hidden/plain.md", "below/.hidden/plain.md", ".trash/old.md", ".archive/old.md"
        ]
        
        for path in paths {
            let file = home.layout.cortexRoot.appendingPathComponent(path)
            
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try "words\n".write(to: file, atomically: true, encoding: .utf8)
        }
        
        // When
        let outcomes = try home.write { database in
            try indexer.reindexFiles(
                StoreTransaction(database),
                home.brain,
                filePaths: paths.map { path in "cortex/\(path)" }
            )
        }
        let scanned = try indexer.scan(home.brain).notes.map(\.id)
        
        // Then
        let read = outcomes.compactMap { outcome in
            if case let .reindexed(noteId, _, _) = outcome.result { noteId } else { nil }
        }
        
        #expect(Set(read) == ["plain", "below.plain"])
        #expect(Set(scanned) == Set(read))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func noteIds() throws -> [String] {
        try home.read { database in try FetchNoteIdsOperation().execute(database) }
    }
}
