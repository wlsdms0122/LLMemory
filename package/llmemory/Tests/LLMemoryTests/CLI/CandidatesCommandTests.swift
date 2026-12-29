//
//  CandidatesCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing

@Suite("CandidatesCommand Tests", .serialized)
struct CandidatesCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-candidates")
    }
    
    // MARK: - Test
    @Test("all gives every kind there is")
    func allGivesEveryKind() {
        // Given
        
        // When
        let result = brain.run(["consolidate", "candidates", "--kind", "all", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(Set(result.jsonObject()?.keys.map { key in key } ?? []) == [
            "split", "costly", "ripple", "reconsolidate", "clusters", "missing_edge", "near_duplicate"
        ])
    }
    
    @Test("a kind gives its own candidates alone")
    func aKindGivesItsOwn() {
        // Given
        brain.applyOperations("""
            {"ops":[{"op":"flag","id":"harbor.pier","kind":"reconsolidate","reason":"test"}],"rationale":"test"}
            """)
        
        // When
        let result = brain.run(["consolidate", "candidates", "--kind", "reconsolidate", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.ids() == ["harbor.pier"], "\(result.standardOutput)")
    }
    
    @Test("costly names what was opened, by what it gave, until it is left as it is")
    func costlySurfacesWhatWasOpened() throws {
        // Given
        #expect(brain.run(["query", "get", "harbor.pier"]).succeeded)
        #expect(brain.run(["query", "get", "harbor.pier", "--toc"]).succeeded)
        #expect(brain.run(["query", "get", "harbor.pier", "--no-record"]).succeeded)
        
        // When
        let found = brain.run(["consolidate", "candidates", "--kind", "costly", "--verbose", "--json"])
        let dismissed = brain.applyOperations(
            #"{"ops":[{"op":"dismiss_candidate","id":"harbor.pier","kind":"costly"}],"rationale":"test"}"#
        )
        let left = brain.run(["consolidate", "candidates", "--kind", "costly", "--json"])
        
        // Then
        let row = try #require(found.jsonArray()?.first)
        
        #expect(found.jsonArray()?.count == 1)
        #expect(row["id"] as? String == "harbor.pier")
        #expect(row["share"] as? Double == 1)
        #expect(try abs(#require(row["words_per_opening"] as? Double) - Double(#require(row["word_count"] as? Int))) < 1e-6)
        #expect(dismissed.succeeded, "\(dismissed.standardError)")
        #expect(left.jsonArray()?.isEmpty == true)
    }
    
    @Test("a finding tells what was decided before, and a dismissal names the flags left on the note")
    func whatWasDecidedBeforeIsTold() throws {
        // Given
        #expect(brain.run(["query", "get", "harbor.pier"]).succeeded)
        brain.applyOperations("""
            {"ops":[{"op":"flag","id":"harbor.pier","kind":"reconsolidate","reason":"ask the owner"}],"rationale":"test"}
            """)
        
        // When
        let dismissed = brain.applyOperations(
            #"{"ops":[{"op":"dismiss_candidate","id":"harbor.pier","kind":"split","reason":"one subject"}],"rationale":"test"}"#
        )
        let plain = brain.run(["consolidate", "candidates", "--kind", "costly"])
        let json = brain.run(["consolidate", "candidates", "--kind", "costly", "--json"])
        
        // Then
        let told = try #require((json.jsonArray()?.first?["dismissals"] as? [[String: Any]])?.first)
        
        #expect(dismissed.standardOutput.contains("ask the owner"), "\(dismissed.standardOutput)")
        #expect(plain.standardOutput.contains("dismissed before"), "\(plain.standardOutput)")
        #expect(plain.standardOutput.contains("one subject"), "\(plain.standardOutput)")
        #expect(told["finding"] as? String == "split")
        #expect(told["reason"] as? String == "one subject")
        #expect(told["stands"] as? Bool == true)
    }
    
    @Test("--kind is required: a missing kind is refused, not silently defaulted")
    func missingKindIsRefused() {
        // Given
        
        // When
        let result = brain.run(["consolidate", "candidates"])
        
        // Then
        #expect(result.exitCode != 0)
    }
    
    // MARK: - Public
    // MARK: - Private
}
