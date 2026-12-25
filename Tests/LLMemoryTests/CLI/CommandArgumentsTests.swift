//
//  CommandArgumentsTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
import Testing

@Suite("CommandArguments Tests")
struct CommandArgumentsTests {
    // MARK: - Property
    private let runner = CLIRunner()
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-arguments", seed: false)
    }
    
    // MARK: - Test
    @Test("the options of every call are taken before the command as after it", arguments: [false, true])
    func takesOptionsBeforeTheCommand(joined: Bool) throws {
        // Given
        let options = joined
            ? ["--home=\(brain.path)", "--session-id=evening"]
            : ["--home", brain.path, "--session-id", "evening"]
        
        // When
        let result = runner.run(options + ["query", "search", "lamp", "--tag", "mooring", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids() == ["harbor.pier"])
        #expect(try brain.rows("SELECT DISTINCT session_id FROM events WHERE kind = 'retrieval'") == ["evening"])
    }
    
    @Test("of an option given on both sides the one after the command counts")
    func theLaterOptionCounts() {
        // When
        let result = runner.run(["--home", "/no/such/folder", "query", "list", "--home", brain.path, "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().count == 3)
    }
    
    @Test("an option of one command is refused before it")
    func refusesAnotherOptionBeforeTheCommand() {
        // When
        let result = runner.run(["--limit", "1", "query", "search", "lamp", "--home", brain.path])
        
        // Then
        #expect(result.exitCode == 64)
    }
    
    // MARK: - Private
}
