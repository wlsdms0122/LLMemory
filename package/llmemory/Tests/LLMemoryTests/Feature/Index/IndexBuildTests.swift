//
//  IndexBuildTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("IndexBuild Tests", .serialized)
struct IndexBuildTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a build tells how many notes there are, how many files changed and how many are gone")
    func buildCountsWhatChanged() throws {
        // Given
        for id in ["same", "edited", "gone"] { home.createNote(id: id) }
        
        try home.overwriteBody(of: "edited", with: "## A\nother words\n")
        try FileManager.default.removeItem(at: home.indexedPath(of: "gone"))
        
        // When
        let result = try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        
        // Then
        #expect(result.count == 2)
        #expect(result.changed == 1)
        #expect(result.away == 1)
    }
    
    @Test("what there is to mend comes by path, the faults and the strays in one order")
    func errorsComeByPath() throws {
        // Given
        home.createNote(id: "garden.rose")
        
        try Data("---\ntitle: Rose\nred\n---\n\nwords\n".utf8).write(to: home.indexedPath(of: "garden.rose"))
        
        for name in ["README.md", "Tools.md"] {
            try Data("words\n".utf8).write(to: home.layout.cortexRoot.appendingPathComponent(name))
        }
        
        // When
        let result = try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        
        // Then
        #expect(result.errors.map { error in String(error.prefix { character in character != ":" }) } == [
            "cortex/README.md", "cortex/Tools.md", "cortex/garden/rose.md"
        ])
    }
    
    // MARK: - Public
    // MARK: - Private
}
