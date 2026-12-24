//
//  CandidatesCommandTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation

@Suite("CandidatesCommand Tests", .serialized)
struct CandidatesCommandTests {
    // MARK: - Property
    private let brain: CLIBrain
    
    // MARK: - Initializer
    init() throws {
        brain = try CLIBrain(prefix: "llmemory-cli-candidates")
    }
    
    // MARK: - Test
    // Every kind joins a different set of tables. Running them one by one keeps a broken join from
    // hiding behind a kind that happens to be queried first.
    @Test("every candidate kind resolves its joins", arguments: [
        "split", "costly", "reconsolidate", "enrich_review", "clusters", "missing_edge", "near_duplicate", "all"
    ])
    func candidateKindRunsClean(kind: String) {
        // When
        let result = brain.run(["consolidate", "candidates", "--kind", kind, "--json"])
        
        // Then
        #expect(result.succeeded, "candidates \(kind): \(result.standardError)")
        #expect(!result.standardError.contains("no such column"), "candidates \(kind): \(result.standardError)")
    }
    
    @Test("reconsolidate surfaces the note the seed flagged")
    func reconsolidateSurfacesFlagged() {
        // When
        let result = brain.run(["consolidate", "candidates", "--kind", "reconsolidate", "--json"])
        
        // Then
        let ids = Set((result.jsonArray() ?? []).compactMap { row in
            row["id"] as? String ?? row["note_id"] as? String
        })
        
        #expect(result.succeeded, "\(result.standardError)")
        #expect(ids.contains("tech.log-masking"))
    }
    
    @Test("costly names what was opened, by what it gave, until it is left as it is")
    func costlySurfacesWhatWasOpened() throws {
        // Given
        #expect(brain.run(["query", "get", "tech.log-masking"]).succeeded)
        #expect(brain.run(["query", "get", "tech.log-masking", "--toc"]).succeeded)
        #expect(brain.run(["query", "get", "tech.log-masking", "--no-record"]).succeeded)
        
        // When
        let found = brain.run(["consolidate", "candidates", "--kind", "costly", "--verbose", "--json"])
        let dismissed = brain.applyOps(
            #"{"ops":[{"op":"dismiss_candidate","id":"tech.log-masking","kind":"costly"}],"rationale":"test"}"#
        )
        let left = brain.run(["consolidate", "candidates", "--kind", "costly", "--json"])
        
        // Then
        let row = try #require(found.jsonArray()?.first)
        
        #expect(found.jsonArray()?.count == 1)
        #expect(row["id"] as? String == "tech.log-masking")
        #expect(row["share"] as? Double == 1)
        #expect(try abs(#require(row["words_per_opening"] as? Double) - Double(#require(row["word_count"] as? Int))) < 1e-6)
        #expect(dismissed.succeeded, "\(dismissed.standardError)")
        #expect(left.jsonArray()?.isEmpty == true)
    }
    
    @Test("--kind is required — a missing kind is refused, not silently defaulted")
    func missingKindIsRefused() {
        // When
        let result = brain.run(["consolidate", "candidates"])
        
        // Then
        #expect(result.exitCode != 0)
    }
}
