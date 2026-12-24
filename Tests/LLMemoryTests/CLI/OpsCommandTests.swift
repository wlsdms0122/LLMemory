//
//  OpsCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation

@Suite("OperationsCommand Tests", .serialized)
struct OpsCommandTests {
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
        // When
        let result = brain.run(["operations", "apply", "--json"], standardInput: input)
        
        // Then
        #expect(result.exitCode == 2)
        #expect(result.standardError.contains(input.isEmpty ? "--input" : "invalid JSON"), "\(result.standardError)")
    }
}
