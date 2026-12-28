//
//  InitCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing

@Suite("InitCommand Tests", .serialized)
struct InitCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-init")
    }
    
    // MARK: - Test
    @Test("init on a brain that is there says so, and leaves its notes")
    func initLeavesTheNotes() throws {
        // Given
        let note = brain.noteURL(id: "orchard.apple")
        let before = try String(contentsOf: note, encoding: .utf8)
        
        // When
        let result = brain.run(["init", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["already_initialized"] as? Bool == true)
        #expect(try String(contentsOf: note, encoding: .utf8) == before)
        #expect(brain.run(["query", "get", "orchard.apple"]).succeeded)
    }
    
    @Test("a bundle holds the notes and the database, and nothing beside them")
    func bundleHoldsNotesAndDatabase() throws {
        // Given
        
        // When
        let entries = try FileManager.default.contentsOfDirectory(atPath: brain.path)
        
        // Then
        #expect(Set(entries) == ["cortex", "data"])
    }
    
    @Test("another file in the bundle is left as it is", arguments: ["init", "update"])
    func otherEntryIsLeftAlone(command: String) throws {
        // Given
        let other = brain.file("README.md")
        
        try "mine".write(to: other, atomically: true, encoding: .utf8)
        
        // When
        let result = brain.run([command])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(try String(contentsOf: other, encoding: .utf8) == "mine")
    }
    
    // MARK: - Public
    // MARK: - Private
}
