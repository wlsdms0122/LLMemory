//
//  ReferenceMarkerTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("ReferenceMarker Tests", .serialized)
struct ReferenceMarkerTests {
    // MARK: - Property
    private let home: MemoryHome
    private let links: LinkGraph
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        links = LinkGraph(home)
    }
    
    // MARK: - Test
    @Test("a word, a part of a longer name and a file path cite no note", arguments: [
        "the lamp is lit", "the `lamp_post` is lit", "see `Harbor/lamp.swift`"
    ])
    func unmarkedNameIsNoCitation(text: String) throws {
        // Given
        
        // When
        let references = try referencesFrom("\(text), and `orchard`\n", targets: ["lamp", "orchard"])
        
        // Then
        #expect(references == ["orchard"])
    }
    
    @Test("a citation to a note that does not exist yet is kept, and wires when the target arrives")
    func forwardReferenceMaterializesWhenTargetAppears() throws {
        // Given
        try home.reindexFile(at: try home.writeNoteFile(id: "rm-early", body: "see `rm-late` for details\n"))
        
        // When
        
        // Then
        #expect(try links.referenceEdges(from: "rm-early", to: "rm-late") == 0)
        #expect(try links.markers(from: "rm-early", to: "rm-late") == 1,
            "an unresolved citation must persist as a marker")
        
        // When
        try home.reindexFile(at: try home.writeNoteFile(id: "rm-late", body: "# late\n"))
        
        // Then
        #expect(try links.referenceEdges(from: "rm-early", to: "rm-late") == 1,
            "the edge must materialize once the target exists")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func referencesFrom(_ body: String, targets: [String]) throws -> Set<String> {
        for target in targets {
            try home.reindexFile(at: try home.writeNoteFile(id: target, body: "# \(target)\n"))
        }
        
        try home.reindexFile(at: try home.writeNoteFile(id: "rm-src", body: body))
        
        return try home.read { database in
            Set(try String.fetchAll(
                database,
                sql: "SELECT dst FROM note_links WHERE src='rm-src' AND kind='reference'"
            ))
        }
    }
}
