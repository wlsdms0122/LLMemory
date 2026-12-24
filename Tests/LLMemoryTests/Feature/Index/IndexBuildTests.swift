//
//  IndexBuildTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLiteKit
@testable import LLMemory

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
    
    // MARK: - Private
}
