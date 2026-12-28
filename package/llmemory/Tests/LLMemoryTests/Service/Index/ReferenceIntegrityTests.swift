//
//  ReferenceIntegrityTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/26/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Reference Integrity Tests", .serialized)
struct ReferenceIntegrityTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "garden.rose")
        home.createNote(id: "garden.pond")
        home.createNote(id: "garden.path", content: "## A\nfrom [[garden.path]] to `garden.rose`\n")
    }
    
    // MARK: - Test
    @Test("links that are not what a text cites are reported, with the command that mends them", arguments: [
        ("INSERT INTO note_links (src, dst, kind, created_at) VALUES ('garden.path', 'garden.pond', 'reference', 1)",
            #"only_in_file=[] only_in_db=["garden.pond"]"#),
        ("DELETE FROM note_links WHERE kind = 'reference'",
            #"only_in_file=["garden.rose"] only_in_db=[]"#)
    ])
    func reportsLinksThatAreNotAsCited(change: String, difference: String) throws {
        // Given
        try home.write { database in try database.execute(sql: change) }
        
        // When
        let (_, messages) = try home.verify(level: .l2)
        
        // Then
        let command = "index build --path cortex/garden/path.md"
        
        #expect(messages == ["L2\treference-mismatch\tgarden.path\t\(difference) (run \(command))"])
        
        // When
        try home.write { database in
            _ = try Indexer().reindexFiles(StoreTransaction(database), home.brain, filePaths: ["cortex/garden/path.md"])
        }
        
        // Then
        #expect(try home.verify(level: .l2).ok)
    }
    
    @Test("a citation of a note that is away is no mismatch")
    func passesOverACitationOfAnAwayNote() throws {
        // Given
        try FileManager.default.removeItem(at: home.indexedPath(of: "garden.rose"))
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        let (_, messages) = try home.verify(level: .l2)
        
        // Then
        #expect(messages.isEmpty, "\(messages)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
