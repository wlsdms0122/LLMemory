//
//  PathNormalizationInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("PathNormalizationInvariant Tests", .serialized)
struct PathNormalizationInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("relative() answers from the path alone: a note that does not exist yet still has one")
    func relativeIsExistenceIndependent() {
        // Given
        let root = home.layout.brainRoot
        
        // When
        
        // Then
        #expect(home.layout.relative(of: root.appendingPathComponent("cortex")) == "cortex")
        #expect(home.layout.relative(of: root.appendingPathComponent("cortex/absent.md"))
            == "cortex/absent.md")
        #expect(home.layout.relative(of: home.url.appendingPathComponent("cortex/absent.md"))
            == "cortex/absent.md")
        #expect(home.layout.relative(of: URL(fileURLWithPath: "/etc/passwd")) == nil,
            "a path outside the brain has no relative form")
    }
    
    @Test("the two spellings of a temporary folder are one place")
    func aliasedRootsAreOnePlace() {
        // Given
        
        // When
        
        // Then
        for (root, file) in [("/private/tmp/harbor", "/tmp/harbor/cortex/a.md"), ("/tmp/harbor", "/private/tmp/harbor/cortex/a.md")] {
            #expect(BrainLayout(home: root).relative(of: URL(fileURLWithPath: file)) == "cortex/a.md")
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
