//
//  BundleTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing

@Suite("Bundle Tests")
struct BundleTests {
    // MARK: - Property
    private let runner = CLIRunner()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a bundle that is moved answers as it did where it was")
    func movedBundleAnswersTheSame() throws {
        // Given
        let brain = try CLIBrain(prefix: "llmemory-cli-bundle", seeded: false)
        let moved = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString)/moved.llmemory")
        
        defer { try? FileManager.default.removeItem(at: moved.deletingLastPathComponent()) }
        
        for note in ["bundle.first", "bundle.second"] {
            let created = brain.applyOperations("""
                {"ops":[{"op":"create_note","id":"\(note)","title":"Harbor \(note)","tags":["bundle"],\
                "summary":"where the harbor lies","content":"The harbor of `bundle.first`."}],"rationale":"bundle"}
                """)
            
            #expect(created.succeeded, "\(created.standardError)")
        }
        
        let questions = [
            ["query", "related", "--no-record", "--input", #"{"text":"the harbor"}"#],
            ["query", "search", "harbor", "--no-record", "--verbose"],
            ["query", "neighbors", "--id", "bundle.first", "--no-record"],
            ["query", "get", "bundle.second", "--no-record"],
            ["query", "list", "--verbose"],
            ["query", "lint"],
            ["index", "verify", "integrity", "--level", "3"]
        ]
        let before = questions.map { question in brain.run(question) }
        
        // When
        try FileManager.default.createDirectory(
            at: moved.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.moveItem(at: brain.url, to: moved)
        
        // Then
        for (question, expected) in zip(questions, before) {
            let answer = runner.run(question + ["--home", moved.path])
            
            #expect(expected.exitCode == 0, "\(question): \(expected.standardError)")
            #expect(expected.standardOutput.isEmpty == false)
            #expect(answer.succeeded, "\(question): \(answer.standardError)")
            #expect(answer.standardOutput == expected.standardOutput, "\(question)")
        }
    }
    
    @Test("a folder that is no bundle is refused and left as it is", arguments: [
        ["query", "list"],
        ["index", "build"],
        ["update"]
    ])
    func folderThatIsNoBundleIsRefused(command: [String]) throws {
        // Given
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("llmemory-cli-no-bundle-\(UUID().uuidString)")
        
        defer { try? FileManager.default.removeItem(at: folder) }
        
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        
        // When
        let result = runner.run(command + ["--home", folder.path])
        
        // Then
        #expect(result.exitCode == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
}
