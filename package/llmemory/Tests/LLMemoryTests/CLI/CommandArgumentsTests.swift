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
        #expect(try brain.rows("SELECT label FROM activity_windows") == ["evening"])
    }
    
    @Test("the options of every call are taken from one argument that holds them", arguments: [false, true])
    func takesOptionsFromOneArgument(isBeforeTheCommand: Bool) throws {
        // Given
        let options = ["--home \(brain.path) --session-id evening"]
        let command = ["query", "search", "lamp", "--json"]
        
        // When
        let result = runner.run(isBeforeTheCommand ? options + command : command + options)
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().contains("harbor.pier"))
        #expect(try brain.rows("SELECT label FROM activity_windows") == ["evening"])
    }
    
    @Test("a path that holds spaces is one value in it, as it is written")
    func takesAPathWithSpaces() throws {
        // Given
        let copy = brain.url.deletingLastPathComponent().appendingPathComponent("llmemory  cli \(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: copy) }
        
        try FileManager.default.copyItem(at: brain.url, to: copy)
        
        // When
        let result = runner.run(["query", "list", "--home  \(copy.path)  --json "])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().count == 3)
    }
    
    @Test("what comes after the end of the options is taken as it is")
    func takesTextThatLooksLikeAnOption() {
        // Given
        
        // When
        let result = runner.run(["query", "search", "--home", brain.path, "--json", "--", "--home lamp"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().contains("harbor.pier"))
    }
    
    @Test("of an option given on both sides the one after the command counts")
    func theLaterOptionCounts() {
        // Given
        
        // When
        let result = runner.run(["--home", "/no/such/folder", "query", "list", "--home", brain.path, "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids().count == 3)
    }
    
    @Test("an option of one command is refused before it")
    func refusesAnotherOptionBeforeTheCommand() {
        // Given
        
        // When
        let result = runner.run(["--limit", "1", "query", "search", "lamp", "--home", brain.path])
        
        // Then
        #expect(result.exitCode == 64)
    }
    
    @Test("a word that names no command is what the refusal is about", arguments: [
        ["stats"],
        ["query", "stat"]
    ])
    func refusesTheWordThatNamesNoCommand(words: [String]) {
        // Given
        
        // When
        let after = runner.run(words + ["--home", brain.path, "--json"])
        let before = runner.run(["--home", brain.path] + words)
        
        // Then
        #expect([after.exitCode, before.exitCode] == [64, 64])
        #expect(after.standardError.contains("'\(words.last ?? "")'"), "\(after.standardError)")
        #expect(before.standardError == after.standardError)
    }
    
    @Test("a group called by its other name takes the options of every call")
    func takesOptionsAfterAnAlias() {
        // Given
        
        // When
        let result = brain.run(["ops", "describe", "flag", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
