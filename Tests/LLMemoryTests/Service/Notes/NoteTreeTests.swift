//
//  NoteTreeTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Note Tree Tests", .serialized)
struct NoteTreeTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a tree counts every note below each branch, one level at a time")
    func countsBelowEachBranch() throws {
        // Given
        for id in ["a.b", "a.b.c", "a.d", "e"] { home.createNote(id: id) }
        
        // When
        let top = try tree()
        let under = try tree(below: "a")
        
        // Then
        #expect(top == ["a": 3, "e": 1])
        #expect(under == ["a.b": 2, "a.d": 1])
    }
    
    @Test("the rows of a branch add up to its stats, with one for the note at the branch itself")
    func rowsAddUpToTheStats() throws {
        // Given
        for id in ["m", "m.n", "m.n.o"] { home.createNote(id: id) }
        
        // When
        let rows = try tree(below: "m")
        let stats = try home.read { database in try PrefixStatsOperation(prefix: "m").execute(database) }
        
        // Then
        #expect(rows == ["m": 1, "m.n": 2])
        #expect(stats.total == 3)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func tree(below prefix: String? = nil) throws -> [String: Int] {
        try home.read { database in try FetchTreeOperation(prefix: prefix).execute(database) }
            .reduce(into: [:]) { counts, row in counts[row.prefix] = row.notes }
    }
}
