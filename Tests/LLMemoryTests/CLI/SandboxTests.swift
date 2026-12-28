//
//  SandboxTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/27/26.
//

import Foundation
import Testing

@Suite("Sandbox Tests")
struct SandboxTests {
    // MARK: - Property
    private let runner = CLIRunner()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a brain is made, tried on and written to by a command that may write nowhere but in its folder")
    func brainIsKeptInsideASandbox() throws {
        // Given
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("llmemory-cli-sandbox-\(UUID().uuidString)")
        let home = folder.appendingPathComponent("brain.llmemory")
        
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        
        let creation = """
            {"ops":[{"op":"create_note","id":"harbor.pier","title":"Pier","tags":["harbor"],\
            "summary":"where the boats are tied","content":"rope"}],"rationale":"sandbox"}
            """
        let deletion = #"{"ops":[{"op":"delete_note","id":"harbor.pier","reason":"r"}],"rationale":"sandbox"}"#
        
        // When
        for arguments in [
            ["init"],
            ["operations", "dry-run", "--input", creation],
            ["operations", "apply", "--input", creation],
            ["operations", "apply", "--input", deletion]
        ] {
            let result = runner.run(arguments + ["--home", home.path], sandbox: folder)
            
            // Then
            #expect(result.succeeded, "\(arguments): \(result.standardOutput)\(result.standardError)")
        }
        
        let trashed = home.appendingPathComponent("cortex/.trash/harbor/pier.md")
        
        #expect(FileManager.default.fileExists(atPath: trashed.path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["brain.llmemory"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
