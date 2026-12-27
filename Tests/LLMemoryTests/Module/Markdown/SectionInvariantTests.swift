//
//  SectionInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

@testable import LLMemory
import Testing

@Suite("SectionInvariant Tests")
struct SectionInvariantTests {
    // MARK: - Property
    private let sectionEdit = SectionEdit()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two siblings under one parent share a path, so they collide")
    func siblingDupUnderSameParentDetected() {
        // Given
        
        // When
        let body = "## Harbor\n\n### Compare\n### Compare\nbody\n"
        let collisions = sectionEdit.findPathCollisions(body)
        
        // Then
        #expect(collisions.count == 1)
        #expect(collisions[0].path.display() == "## Harbor > ### Compare")
        #expect(collisions[0].lines == [3, 4])
    }
    
    @Test("the same title under different parents is a different path")
    func sameTitleUnderDifferentParentsIsOK() {
        // Given
        
        // When
        let body = "## A\n### Status\nfoo\n\n## B\n### Status\nbar\n"
        
        // Then
        #expect(sectionEdit.findPathCollisions(body).isEmpty)
    }
    
    @Test("every colliding path is reported, not just the first")
    func multipleCollisionsAllReported() {
        // Given
        
        // When
        let body = "## A\nx\n## A\ny\n## B\n### C\n### C\nz\n"
        let paths = sectionEdit.findPathCollisions(body).map { collision in collision.path.display() }.sorted()
        
        // Then
        #expect(paths == ["## A", "## B > ### C"])
    }
    
    @Test("a path repeated three times records all three lines")
    func threeOccurrencesAllLinesRecorded() {
        // Given
        
        // When
        let body = "## A\n## A\n## A\n"
        let collisions = sectionEdit.findPathCollisions(body)
        
        // Then
        #expect(collisions.count == 1)
        #expect(collisions[0].lines == [1, 2, 3])
    }
    
    @Test("a body whose sections are all addressable passes the assertion")
    func assertResolvableCleanBodyPasses() throws {
        // Given
        
        // When
        
        // Then
        try sectionEdit.assertResolvable("## A\nbody\n## B\nbody\n")
    }
    
    @Test("a body with a collision throws, naming the note it came from")
    func assertResolvableCollisionRaises() {
        // Given
        
        // When
        let error = #expect(throws: SectionError.self) {
            try sectionEdit.assertResolvable("## A\n## A\n", noteId: "test-note")
        }
        
        // Then
        #expect(error?.description.contains("test-note") == true)
    }
    
    // MARK: - Public
    // MARK: - Private
}
