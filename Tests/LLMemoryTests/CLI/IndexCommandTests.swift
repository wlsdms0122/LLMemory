//
//  IndexCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation

@Suite("IndexCommand Tests", .serialized)
struct IndexCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-index", seed: false)
    }
    
    // MARK: - Test
    @Test("a build reads what was changed by hand", arguments: [["index", "build"], ["index", "build", "--rebuild"]])
    func buildReadsAChangedFile(command: [String]) throws {
        // Given
        let file = brain.noteURL(id: "orchard.apple")
        
        try (String(contentsOf: file, encoding: .utf8) + "A ladder leans on the tree.\n")
            .write(to: file, atomically: true, encoding: .utf8)
        
        let before = brain.run(["query", "search", "ladder", "--json"])
        
        // When
        let result = brain.run(command + ["--json"])
        
        // Then
        #expect(before.ids().isEmpty)
        #expect(result.succeeded, "\(result.standardError)")
        #expect(brain.run(["query", "search", "ladder", "--json"]).ids() == ["orchard.apple"])
    }
    
    @Test("--rebuild makes the vectors again too")
    func rebuildMakesTheVectors() {
        // When
        let result = brain.run(["index", "build", "--rebuild", "--json"])
        
        // Then
        #expect(result.jsonObject()?["vectors"] as? Int == 3, "\(result.standardOutput)")
    }
    
    @Test("--path tells the files that were read from those that were not, and fails for these")
    func readsTheFilesThatAreThere() {
        // Given
        let existing = brain.noteURL(id: "harbor.pier").path
        let missing = brain.file("cortex/missing.md").path
        
        // When
        let clean = brain.run(["index", "build", "--path", existing, "--json"])
        let mixed = brain.run(["index", "build", "--path", existing, missing, "--json"])
        
        // Then
        #expect(clean.succeeded, "\(clean.standardError)")
        #expect(clean.jsonObject()?["reindexed"] as? Int == 1)
        #expect(mixed.exitCode == 1)
        #expect(mixed.standardError.contains("missing.md"), "\(mixed.standardError)")
        #expect(mixed.jsonObject()?["reindexed"] as? Int == 1, "\(mixed.standardOutput)")
    }
    
    @Test("verify sources tells a note whose source changed")
    func verifySourcesTellsAChange() throws {
        // Given
        let source = brain.file("ladder.txt")
        
        try "short".write(to: source, atomically: true, encoding: .utf8)
        brain.applyOps("""
            {"ops":[{"op":"set_frontmatter","id":"orchard.apple","fields":{"source":["\(source.path)"]}}],"rationale":"test"}
            """)
        
        let fresh = brain.run(["query", "list", "--source-stale", "--json"])
        
        try "tall".write(to: source, atomically: true, encoding: .utf8)
        
        // When
        let result = brain.run(["index", "verify", "sources", "--json"])
        
        // Then
        #expect(fresh.succeeded && fresh.ids().isEmpty, "\(fresh.standardError)")
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["became_stale"] as? Int == 1)
        #expect(brain.run(["query", "list", "--source-stale", "--json"]).ids() == ["orchard.apple"])
    }
    
    @Test("verify terms judges the terms that wait")
    func verifyTermsJudgesWhatWaits() {
        // Given
        brain.applyOps("""
            {"ops":[{"op":"add_retrieval_terms","id":"harbor.lighthouse","kind":"alias","terms":["beacon"]}],"rationale":"test"}
            """)
        
        // When
        let result = brain.run(["index", "verify", "terms", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["still_pending"] as? Int == 1, "\(result.standardOutput)")
    }
    
    @Test("vector gives every note a vector")
    func vectorGivesEveryNoteOne() {
        // When
        let result = brain.run(["index", "vector", "--json"])
        
        // Then
        #expect(result.jsonObject()?["skipped"] as? Bool == false, "\(result.standardError)")
        #expect(result.jsonObject()?["note_count"] as? Int == 3)
    }
}
