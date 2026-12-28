//
//  IndexOrphanPopulationInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("IndexOrphanPopulationInvariant Tests", .serialized)
struct IndexOrphanPopulationInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let indexer = Indexer()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a file with a fault is still its note, and its usage and the rest of what it says stay", arguments: [false, true])
    func aFaultyFileIsStillItsNote(rebuild: Bool) throws {
        // Given
        home.createNote(id: "opx", content: "## A\nbody\n")
        
        let file = try home.indexedPath(of: "opx")
        
        try "---\ntitle: kept\ntags: unclosed]\n---\n\nwords\n".write(to: file, atomically: true, encoding: .utf8)
        
        // When
        let result = try indexer.buildLocked(home.connection(), home.brain, rebuild: rebuild)
        
        // Then
        let title = try home.read { database in try String.fetchOne(database, sql: "SELECT title FROM notes WHERE id='opx'") }
        let usage = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM note_usage WHERE note_id='opx'")
        }
        
        #expect(result.away == 0)
        #expect(result.faults.map(\.fault.line) == [3])
        #expect(title == "kept")
        #expect(usage == 1)
    }
    
    @Test("a folder or a file that cannot be looked at stops the reading, and every note stays", arguments: ["cortex/shut", "cortex/shut/in.md"])
    func whatCannotBeLookedAtIsNotGone(path: String) throws {
        // Given
        home.createNote(id: "shut.in", content: "## A\nbody\n")
        home.createNote(id: "gone", content: "## A\nbody\n")
        
        try FileManager.default.removeItem(at: try home.indexedPath(of: "gone"))
        
        let shut = home.url.appendingPathComponent(path).path
        
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: shut)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shut) }
        
        // When
        #expect { try indexer.buildLocked(home.connection(), home.brain, rebuild: false) } throws: { error in
            "\(error)".contains(path)
        }
        
        // Then
        #expect(try ids() == ["gone", "shut.in"])
    }
    
    @Test("what cannot be looked at in the trash stops nothing")
    func theTrashIsNotLookedAt() throws {
        // Given
        home.createNote(id: "here", content: "## A\nbody\n")
        
        let trash = home.layout.trash
        
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: trash.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: trash.path) }
        
        // When
        
        // Then
        #expect(try indexer.buildLocked(home.connection(), home.brain, rebuild: false).count == 1)
    }
    
    @Test("a link to a file is a file, and a link to a folder is not entered")
    func links() throws {
        // Given
        let outside = home.url.appendingPathComponent("outside")
        
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try "words\n".write(to: outside.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
        
        for (link, target) in [("linked.md", outside.appendingPathComponent("a.md")), ("folder", outside)] {
            try FileManager.default.createSymbolicLink(
                at: home.layout.cortexRoot.appendingPathComponent(link),
                withDestinationURL: target
            )
        }
        
        // When
        let built = try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        let read = try home.write { database in
            try indexer.reindexFiles(StoreTransaction(database), home.brain, filePaths: ["cortex/linked.md"])
        }
        
        // Then
        #expect(built.errors.isEmpty)
        #expect(try ids() == ["linked"])
        #expect(read.allSatisfy { outcome in if case .reindexed("linked", _, _) = outcome.result { true } else { false } })
    }
    
    @Test("a cortex that is itself a link to a folder is looked into")
    func linkedCortex() throws {
        // Given
        home.createNote(id: "a", content: "## A\nbody\n")
        
        let moved = home.url.appendingPathComponent("elsewhere")
        
        try FileManager.default.moveItem(at: home.layout.cortexRoot, to: moved)
        try FileManager.default.createSymbolicLink(at: home.layout.cortexRoot, withDestinationURL: moved)
        
        // When
        let result = try indexer.buildLocked(home.connection(), home.brain, rebuild: false)
        
        // Then
        #expect(result.count == 1)
        #expect(result.away == 0)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func ids() throws -> [String] {
        try home.read { database in try String.fetchAll(database, sql: "SELECT id FROM notes ORDER BY id") }
    }
}
