//
//  TemplateTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

@testable import LLMemory
import Testing

@Suite("Template Tests")
struct TemplateTests {
    // MARK: - Property
    private let sut = Template()
    
    private let text = """
    # Background
    What came before.
    # Plan
    How it is done.
    ## Steps
    One line each.
    ## Risks
    What may fail.
    # Notes
    The rest.
    """
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a template's headings are the frame, and what is below each is its guide")
    func parsesHeadingsAndGuides() {
        // Given
        
        // When
        let frame = sut.parseFrame(text)
        
        // Then
        #expect(frame.map(\.title) == ["Background", "Plan", "Notes"])
        #expect(frame[0].guide == "What came before.")
        #expect(frame[1].children.map(\.title) == ["Steps", "Risks"])
        #expect(frame[1].children[0].guide == "One line each.")
    }
    
    @Test("a document with the frame's headings is valid, whatever is below them", arguments: [
        "# Background\nx\n# Plan\n## Steps\n- a\n## Risks\ny\n# Notes\nz\n",
        "# Background\n# Plan\n## Steps\n### Of my own\nx\n## Risks\n# Notes\n"
    ])
    func acceptsWhatFollowsTheFrame(document: String) {
        // Given
        
        // When
        
        // Then
        #expect(sut.validate(documentBody: document, frame: sut.parseFrame(text)) == nil)
    }
    
    @Test("a document that departs from the frame is told where", arguments: [
        ("# Background\n# Plan\n## Steps\n# Notes\n", "required section missing: '# Plan > ## Risks'"),
        ("# Background\n# Plan\n## Steps\n## Risks\n# Extra\n# Notes\n", "section not in the frame: '# Extra'"),
        ("# Plan\n## Steps\n## Risks\n# Background\n# Notes\n", "section out of the frame's order"),
        ("# Background\n# Plan\n## Steps\n## Steps\n## Risks\n# Notes\n", "required section repeated: '# Plan > ## Steps'"),
        ("# Background\n# Plan\n## 1. Steps\n## Risks\n# Notes\n", "the frame has '# Plan > ## Steps'"),
        ("# Background\n# Plan\n### Steps\n## Risks\n# Notes\n", "the frame has '# Plan > ## Steps'")
    ])
    func refusesWhatDepartsFromTheFrame(document: String, reason: String) throws {
        // Given
        
        // When
        let error = try #require(sut.validate(documentBody: document, frame: sut.parseFrame(text)))
        
        // Then
        #expect(error.contains(reason), "\(error)")
    }
    
    @Test("headings that differ only in case, a number or a bullet are one title to a frame", arguments: [
        "## step", "## 1. Step", "## - Step"
    ])
    func refusesAFrameWithATitleTwice(heading: String) throws {
        // Given
        
        // When
        let frame = sut.parseFrame("# Plan\n## Step\n\(heading)\n")
        let error = try #require(sut.validate(documentBody: "# Plan\n## Step\n", frame: frame))
        
        // Then
        #expect(error.contains("twice at one level"), "\(error)")
    }
    
    @Test("a scaffold is the frame's headings and nothing else")
    func scaffoldsTheHeadings() {
        // Given
        
        // When
        
        // Then
        #expect(sut.scaffold(sut.parseFrame(text)).split(separator: "\n") == [
            "# Background", "# Plan", "## Steps", "## Risks", "# Notes"
        ])
    }
    
    // MARK: - Public
    // MARK: - Private
}
