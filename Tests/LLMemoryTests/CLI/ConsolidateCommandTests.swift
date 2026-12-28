//
//  ConsolidateCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import Testing

@Suite("ConsolidateCommand Tests", .serialized)
struct ConsolidateCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-consolidate", seed: false)
    }
    
    // MARK: - Test
    @Test("integrate leaves no pass undone")
    func integrateLeavesNoPassUndone() {
        // Given
        
        // When
        let result = brain.run(["consolidate", "integrate", "--json"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.jsonObject()?["degraded_passes"] as? [String] == [])
    }
    
    @Test("report names the tags of a single note")
    func reportNamesRareTags() {
        // Given
        
        // When
        let result = brain.run(["consolidate", "report", "--json"])
        
        // Then
        let rare = result.jsonObject()?["rare_tags"] as? [[String: Any]] ?? []
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(Set(rare.compactMap { row in row["tag"] as? String }) == ["mooring", "orchard"])
    }
    
    @Test("the plain summary writes a count of none as a number")
    func plainSummaryWritesCounts() {
        // Given
        
        // When
        let result = brain.run(["consolidate", "integrate"])
        
        // Then
        #expect(result.succeeded, "\(result.standardError)")
        #expect(result.standardOutput.range(of: #"(?m)\s0$"#, options: .regularExpression) != nil, "\(result.standardOutput)")
        #expect(result.standardOutput.range(of: "true|false", options: [.regularExpression, .caseInsensitive]) == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
