//
//  SourceDriftTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("Source Drift Tests", .serialized)
struct SourceDriftTests {
    private struct Baseline: Equatable {
        // MARK: - Property
        let hash: String
        let isStale: Bool
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    private let home: MemoryHome
    
    private let frontmatter = Frontmatter()
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note is stale while its source differs from what it was, and fresh again once it does not")
    func staleWhileTheSourceDiffers() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        
        // When
        let untouched = try verify()
        
        try writeSource("second")
        let changed = try verify()
        
        try writeSource("first")
        let restored = try verify()
        
        // Then
        #expect(untouched.stillFresh == 1)
        #expect(changed.becameStale == 1)
        #expect(changed.stillFresh == 0)
        #expect(restored.recovered == 1)
        #expect(try baseline(of: "harbor")?.isStale == false)
    }
    
    @Test("losing one of several sources is a change")
    func losingOneOfSeveral() throws {
        // Given
        let kept = try writeSource("first")
        let lost = try writeSource("second", at: "other.txt")
        try writeNote("harbor", sources: [kept.path, lost.path])
        
        // When
        try FileManager.default.removeItem(at: lost)
        _ = try verify()
        
        // Then
        #expect(try baseline(of: "harbor")?.isStale == true)
    }
    
    @Test("a source that names no file on this machine is not tracked")
    func opaqueSourceIsNotTracked() throws {
        // Given
        
        // When
        try writeNote("harbor", sources: ["https://example.com/x", "2026-06-25", "folder/x.txt"])
        
        // Then
        #expect(try baseline(of: "harbor") == nil)
    }
    
    @Test("of several sources those that are files are tracked")
    func fileAmongOpaqueSourcesIsTracked() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path, "https://example.com/x"])
        
        // When
        try FileManager.default.removeItem(at: source)
        _ = try verify()
        
        // Then
        #expect(try baseline(of: "harbor")?.isStale == true)
    }
    
    @Test("a declaration that cannot be read is reported, and what was known of the sources stays")
    func faultKeepsTheBaseline() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        try writeSource("second")
        _ = try verify()
        let before = try baseline(of: "harbor")
        
        // When
        try writeFile("harbor", source: "[\(source.path)]")
        let result = try verify()
        
        // Then
        #expect(before?.isStale == true)
        #expect(result.unreadable.count == 1)
        #expect(result.unreadable.first?.contains("harbor") == true)
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("a note whose file is gone is reported, and what was known of its sources stays")
    func missingNoteFileKeepsTheBaseline() throws {
        // Given
        let file = try writeNote("harbor", sources: [try writeSource("first").path])
        let before = try baseline(of: "harbor")
        
        // When
        try FileManager.default.removeItem(at: file)
        let result = try verify()
        
        // Then
        #expect(result.unreadable.count == 1)
        #expect(before != nil)
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("a reading while the declaration is a fault keeps the drift that was seen, for when the line is mended")
    func readingKeepsTheBaselineThroughAFault() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        try writeSource("second")
        
        // When
        for line in ["[\(source.path)]", "[\"\(source.path)\"]"] {
            try writeFile("harbor", source: line)
            _ = try Indexer().buildLocked(home.connection(), home.brain)
        }
        
        // Then
        #expect(try verify().becameStale == 1)
    }
    
    @Test("integrate finishes and counts the declarations it could not read")
    func integrateCountsUnreadableDeclarations() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        try writeFile("harbor", source: "[\(source.path)]")
        
        // When
        let output = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        #expect(output.summary.sourcesUnreadable == 1)
    }
    
    @Test("indexing a note again does not take its sources as they are now for what they were")
    func reindexKeepsTheBaseline() throws {
        // Given
        let file = try writeNote("harbor", sources: [try writeSource("first").path])
        let before = try driftedBaseline(of: "harbor")
        
        // When
        try (String(contentsOf: file, encoding: .utf8) + "\nmore\n").write(to: file, atomically: true, encoding: .utf8)
        try home.reindexFile(at: file)
        
        // Then
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("a rebuild keeps the drift that was seen")
    func rebuildKeepsTheBaseline() throws {
        // Given
        try writeNote("harbor", sources: [try writeSource("first").path])
        let before = try driftedBaseline(of: "harbor")
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("rebase_source takes the sources as they are now")
    func rebaseTakesTheSourcesAsTheyAre() throws {
        // Given
        try writeNote("harbor", sources: [try writeSource("first").path])
        let before = try driftedBaseline(of: "harbor")
        
        // When
        let result = home.apply(["op": "rebase_source", "id": "harbor", "reason": "checked"])
        
        // Then
        let after = try baseline(of: "harbor")
        
        #expect(result.status == "ok", "\(result.error)")
        #expect(after?.isStale == false)
        #expect(after?.hash != before.hash)
        #expect(try verify().stillFresh == 1)
    }
    
    @Test("rebase_source is refused for a note without a tracked source")
    func rebaseNeedsATrackedSource() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": "rebase_source", "id": "harbor", "reason": "checked"])
        
        // Then
        #expect(result.status != "ok")
    }
    
    @Test("another declaration is tracked from what its sources are now", arguments: ["set_frontmatter", "merge_notes"])
    func anotherDeclarationIsANewBaseline(name: String) throws {
        // Given
        try writeNote("harbor", sources: [try writeSource("first").path])
        home.createNote(id: "orchard")
        _ = try driftedBaseline(of: "harbor")
        let other = try writeSource("third", at: "other.txt")
        
        // When
        let result = home.apply(
            name == "set_frontmatter"
                ? ["op": name, "id": "harbor", "fields": ["source": [other.path]]]
                : [
                    "op": name, "into_id": "harbor", "from_ids": ["orchard"], "merged_content": "## A\nmerged\n",
                    "summary": "s", "tags": ["flow"], "source": [other.path]
                ]
        )
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try baseline(of: "harbor")?.isStale == false)
        #expect(try verify().stillFresh == 1)
        
        try writeSource("fourth", at: "other.txt")
        
        #expect(try verify().becameStale == 1)
    }
    
    @Test("giving the same declaration again does not clear the drift")
    func sameDeclarationKeepsTheBaseline() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        let before = try driftedBaseline(of: "harbor")
        
        // When
        let result = home.apply([
            "op": "set_frontmatter", "id": "harbor", "fields": ["summary": "updated", "source": [source.path]]
        ])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("the notes of a split have the drift of the note, whether they are given its declaration or keep it")
    func splitPassesOnTheBaseline() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path], body: "## A\nboats\n## B\nlamps\n")
        let before = try driftedBaseline(of: "harbor")
        
        // When
        let result = home.apply(["op": "split_note", "from_id": "harbor", "into": [
            ["id": "boat", "title": "A", "tags": ["flow"], "summary": "s", "sections": ["## A"], "source": [source.path]],
            ["id": "lamp", "title": "B", "tags": ["flow"], "summary": "s", "sections": ["## B"]]
        ]])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try baseline(of: "boat") == before)
        #expect(try baseline(of: "lamp") == before)
    }
    
    @Test("a source that is no text is refused by a dry run and by the operation")
    func malformedSourceIsRefused() async throws {
        // Given
        for source in [[123], [NSNull()], [""], [["key": "value"]]] as [Any] {
            // When
            let operation: [String: Any] = [
                "op": "create_note", "id": "harbor", "title": "t", "summary": "s",
                "tags": ["flow"], "content": "# body", "source": source
            ]
            
            // Then
            #expect(try await home.dryRun([operation]).status == "rejected", "\(source)")
            #expect(home.apply(operation).status != "ok", "\(source)")
        }
    }
    
    @Test("a refused declaration leaves the one the note has")
    func refusedDeclarationChangesNothing() throws {
        // Given
        let source = try writeSource("first")
        try writeNote("harbor", sources: [source.path])
        let before = try baseline(of: "harbor")
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["source": [123]]])
        
        // Then
        #expect(result.status != "ok")
        #expect(before != nil)
        #expect(try declared(by: "harbor") == [source.path])
        #expect(try baseline(of: "harbor") == before)
    }
    
    @Test("an empty list takes the declaration away")
    func emptyListClearsTheDeclaration() throws {
        // Given
        try writeNote("harbor", sources: [try writeSource("first").path])
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["source": [String]()]])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try declared(by: "harbor").isEmpty)
        #expect(try baseline(of: "harbor") == nil)
    }
    
    @Test("a source given as one text is a list of one")
    func oneTextIsOneSource() throws {
        // Given
        
        // When
        let result = home.createNote(id: "harbor", fields: ["source": "/folder/a.txt"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try declared(by: "harbor") == ["/folder/a.txt"])
    }
    
    // MARK: - Public
    // MARK: - Private
    @discardableResult
    private func writeSource(_ text: String, at name: String = "source.txt") throws -> URL {
        let file = home.url.appendingPathComponent(name)
        try text.write(to: file, atomically: true, encoding: .utf8)
        
        return file
    }
    
    @discardableResult
    private func writeNote(_ id: String, sources: [String], body: String = "# body\n") throws -> URL {
        let list = sources.map { source in "\"\(source)\"" }.joined(separator: ", ")
        let file = try writeFile(id, source: "[\(list)]", body: body)
        try home.reindexFile(at: file)
        
        return file
    }
    
    /// Writes the note's file and leaves the index as it is.
    @discardableResult
    private func writeFile(_ id: String, source: String, body: String = "# body\n") throws -> URL {
        let file = home.layout.file(forId: id)
        
        try "---\ntitle: t\npriority: lazy\ntags: [flow]\nsummary: s\nsource: \(source)\n---\n\n\(body)"
            .write(to: file, atomically: true, encoding: .utf8)
        
        return file
    }
    
    private func verify() throws -> SourceVerifyResult {
        try home.write { database in try SourceVerifier().verifyAll(StoreTransaction(database), home.brain) }
    }
    
    /// Changes the source and has the change seen.
    private func driftedBaseline(of id: String) throws -> Baseline {
        try writeSource("second")
        _ = try verify()
        let drifted = try #require(try baseline(of: id))
        
        #expect(drifted.isStale)
        
        return drifted
    }
    
    private func baseline(of id: String) throws -> Baseline? {
        try home.read { database in
            try Row.fetchOne(
                database,
                sql: "SELECT source_hash, source_stale FROM note_source WHERE note_id = ?",
                arguments: [id]
            )
                .map { row in Baseline(hash: row["source_hash"], isStale: (row["source_stale"] as Int) == 1) }
        }
    }
    
    private func declared(by id: String) throws -> [String] {
        try frontmatter.parse(home.bodyText(of: id)).0.source
    }
}
