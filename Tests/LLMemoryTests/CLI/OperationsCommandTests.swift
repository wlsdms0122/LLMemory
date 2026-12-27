//
//  OperationsCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing

@Suite("OperationsCommand Tests", .serialized)
struct OperationsCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-ops", seeded: false, seed: false)
    }
    
    // MARK: - Test
    @Test("a request comes as an argument or on standard input, and a dry run keeps nothing of it", arguments: [true, false])
    func dryRunKeepsNothing(isArgument: Bool) {
        // Given
        let request = """
            {"ops":[{"op":"create_note","id":"orchard.pear","title":"Pear","summary":"summary",\
            "tags":["orchard"],"content":"## Fruit\\nbody\\n"}],"rationale":"test"}
            """
        
        // When
        let result = isArgument
            ? brain.run(["operations", "dry-run", "--json", "--input", request])
            : brain.run(["operations", "dry-run", "--json"], standardInput: request)
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["op_count"] as? Int == 1)
        #expect(brain.run(["query", "list", "--json"]).ids().isEmpty)
    }
    
    @Test("input that is no JSON exits with 2, and what is missing is asked for by its option", arguments: ["", "{not json"])
    func inputThatIsNoJSONIsRefused(input: String) {
        // Given
        
        // When
        let result = brain.run(["operations", "apply", "--json"], standardInput: input)
        
        // Then
        #expect(result.exitCode == 2)
        #expect(result.standardError.contains(input.isEmpty ? "--input" : "invalid JSON"), "\(result.standardError)")
    }
    
    @Test("the answer names the note that still cites one that ended", arguments: ["dry-run", "apply"])
    func answerNamesTheCitingNote(command: String) {
        // Given
        brain.applyOperations(##"""
            {"ops":[{"op":"create_note","id":"orchard.pear","title":"t","summary":"s","tags":["t"],"content":"x"},
            {"op":"create_note","id":"orchard.shed","title":"t","summary":"s","tags":["t"],"content":"see `orchard.pear`"}]}
            """##)
        
        // When
        let result = brain.run([
            "operations", command,
            "--input", ##"{"ops":[{"op":"delete_note","id":"orchard.pear","reason":"r","force":true}]}"##
        ])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.standardOutput.contains("orchard.shed still cites orchard.pear"), "\(result.standardOutput)")
    }
    
    @Test("an operation there is none of is answered with those there are")
    func unknownOperationIsAnsweredWithTheNames() {
        // Given
        
        // When
        let described = brain.run(["operations", "describe", "delete"])
        let applied = brain.run(["operations", "apply", "--input", ##"{"ops":[{"op":"delete","id":"orchard.pear"}]}"##])
        
        // Then
        #expect(described.standardError.contains("delete_note"), "\(described.standardError)")
        #expect(applied.standardOutput.contains("delete_note"), "\(applied.standardOutput)")
    }
    
    @Test("a description says what the operation refuses beyond the form of its fields", arguments: [
        ("invalidate", "Refused for an eager note"), ("create_note", "refused when empty")
    ])
    func descriptionSaysWhatIsRefused(operation: String, refusal: String) {
        // Given
        
        // When
        let described = brain.run(["operations", "describe", operation])
        
        // Then
        #expect(described.standardOutput.contains(refusal), "\(described.standardOutput)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
