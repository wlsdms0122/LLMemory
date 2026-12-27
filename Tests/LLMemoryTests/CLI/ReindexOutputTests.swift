//
//  ReindexOutputTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/9/26.
//

@testable import LLMemory
@testable import LLMemoryCLI
import Testing

/// Checks how reindex outcomes map to the return code and failure list. Any failure or file fault makes the return code
/// nonzero. `ReindexOutput` is built directly from outcomes, so no home is needed.
@Suite("ReindexOutput Tests")
struct ReindexOutputTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("all successes map to return code 0 and keep both path meanings")
    func allSuccessesMapToReturnCodeZero() {
        // Given
        let outcomes = [
            Indexer.ReindexOutcome(
                filePath: "brain/cortex/flow/a.md",
                result: .reindexed(noteId: "a", relativePath: "cortex/a.md", faults: [])
            )
        ]
        
        // When
        let output = IndexBuild.ReindexOutput(outcomes: outcomes)
        
        // Then
        #expect(output.returnCode == 0)
        #expect(output.reindexed == 1)
        #expect(output.failures.isEmpty)
        #expect(output.files.first?.path == "brain/cortex/flow/a.md")
        #expect(output.files.first?.relativePath == "cortex/a.md")
        #expect(output.files.first?.noteId == "a")
        #expect(output.files.first?.error == nil)
    }
    
    @Test("one failure flips the return code and stays out of the reindexed count")
    func oneFailureFlipsTheReturnCode() {
        // Given
        let outcomes = [
            Indexer.ReindexOutcome(
                filePath: "brain/cortex/flow/a.md",
                result: .reindexed(noteId: "a", relativePath: "cortex/a.md", faults: [])
            ),
            Indexer.ReindexOutcome(
                filePath: "brain/.trash/flow/b.md",
                result: .failure("not a live note")
            )
        ]
        
        // When
        let output = IndexBuild.ReindexOutput(outcomes: outcomes)
        
        // Then
        #expect(output.returnCode == 1)
        #expect(output.reindexed == 1)
        #expect(output.failures.count == 1)
        #expect(output.failures.first?.path == "brain/.trash/flow/b.md")
        #expect(output.failures.first?.relativePath == nil)
        #expect(output.failures.first?.error == "not a live note")
    }
    
    @Test("a file read with a fault counts as reindexed, and still flips the return code")
    func faultFlipsTheReturnCode() {
        // Given
        let fault = NoteFileFault(path: "cortex/a.md", fault: FrontmatterFault(line: 3, reason: .noField))
        let outcomes = [
            Indexer.ReindexOutcome(
                filePath: "a.md",
                result: .reindexed(noteId: "a", relativePath: "cortex/a.md", faults: [fault])
            )
        ]
        
        // When
        let output = IndexBuild.ReindexOutput(outcomes: outcomes)
        
        // Then
        #expect(output.returnCode == 1)
        #expect(output.reindexed == 1)
        #expect(output.failures.isEmpty)
        #expect(output.files.first?.faults == ["cortex/a.md: line 3: not a 'key: value' field"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
