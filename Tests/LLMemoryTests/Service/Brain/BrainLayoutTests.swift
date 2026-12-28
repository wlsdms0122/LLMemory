//
//  BrainLayoutTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("BrainLayout Tests", .serialized)
struct BrainLayoutTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note is found while an editor saves it, which makes another file and puts it in the note's place", arguments: [
        "rose.md.draft",
        ".!123!rose.md"
    ])
    func savingStopsNoReading(draftName: String) async throws {
        // Given
        let file = try home.writeNoteFile(id: "garden.rose", body: "Water it.")
        let layout = home.layout
        
        let editor = Task.detached {
            while !Task.isCancelled {
                let draft = file.deletingLastPathComponent().appendingPathComponent(draftName)
                
                try Data("Water it.".utf8).write(to: draft)
                
                guard rename(draft.path, file.path) == 0 else { throw TestFailure("not saved") }
            }
        }
        
        // When
        let found = Result { try (0..<3_000).map { _ in try layout.scanNotes().map { note in note.relativePath } } }
        
        editor.cancel()
        try await editor.value
        
        // Then
        #expect(try found.get().allSatisfy { paths in paths.contains("cortex/garden/rose.md") })
    }
    
    // MARK: - Public
    // MARK: - Private
}
