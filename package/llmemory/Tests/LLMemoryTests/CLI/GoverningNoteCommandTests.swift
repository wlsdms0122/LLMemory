//
//  GoverningNoteCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Governing Note Command Tests", .serialized)
struct GoverningNoteCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(seeded: false)
        brain.applyOperations("""
            {"ops":[{"op":"create_note","id":"rule","title":"Rule","summary":"how to flag","tags":["flow"],\
            "content":"## A\\nx\\n","governs":["flag","deploy"]}],"rationale":"test"}
            """)
    }
    
    // MARK: - Test
    @Test("every command that takes an operation prints the notes about it", arguments: [
        ["operations", "describe", "flag"],
        ["operations", "dry-run", "--input", #"{"ops":[{"op":"flag"}]}"#],
        ["operations", "apply", "--input", #"{"ops":[{"op":"flag"}]}"#]
    ])
    func printsGoverningNotes(command: [String]) throws {
        // Given
        
        // When
        let plain = brain.run(command)
        let json = try #require(brain.run(command + ["--json"]).json() as? [String: Any])
        
        // Then
        let given = try #require(json["governed_by"] as? [[String: String]])
        
        #expect(given == [["id": "rule", "title": "Rule", "summary": "how to flag"]])
        #expect(plain.standardOutput.contains("governed by:"))
        #expect(plain.standardOutput.contains("how to flag"))
    }
    
    @Test("a session that was given the note is not given it again, and the field is left out")
    func saysItOnce() throws {
        // Given
        let command = ["operations", "describe", "flag", "--session-id", "x", "--json"]
        
        // When
        let first = try #require(brain.run(command).json() as? [String: Any])
        let second = try #require(brain.run(command).json() as? [String: Any])
        
        // Then
        #expect(first["governed_by"] != nil)
        #expect(second["governed_by"] == nil)
        #expect(second["fields"] != nil)
    }
    
    @Test("the notes about any action are listed by its name")
    func listsByName() throws {
        // Given
        
        // When
        let found = try #require(brain.run(["query", "list", "--governs", "deploy", "--json"]).json() as? [[String: Any]])
        let none = try #require(brain.run(["query", "list", "--governs", "commit", "--json"]).json() as? [[String: Any]])
        
        // Then
        #expect(found.compactMap { row in row["id"] as? String } == ["rule"])
        #expect(none.isEmpty)
        #expect(!brain.run(["query", "list", "--governs", "create-note"]).succeeded)
    }
    
    // MARK: - Public
    // MARK: - Private
}
