//
//  InitCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation

@Suite("InitCommand Tests", .serialized)
struct InitCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-init")
    }
    
    // MARK: - Test
    @Test("init on an already-initialized home says so instead of re-seeding it")
    func initIsIdempotent() {
        // When
        let result = brain.run(["init", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["already_initialized"] as? Bool == true)
    }
    
    @Test("a bundle holds the notes and the database, and nothing beside them")
    func bundleHoldsNotesAndDatabase() throws {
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
}
