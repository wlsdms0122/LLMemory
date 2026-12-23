//
//  NoteFileOperationTests.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

// What the cases of LLMEMORY-5 cannot ask: operations a case has no event for, links, and what cannot be looked at.
@Suite("Note File Operation Tests", .serialized)
struct NoteFileOperationTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("no operation makes a note where a file is that was not read yet", arguments: [
        #"{"op":"create_note","id":"new","title":"t","summary":"s","tags":["t"],"content":"x"}"#,
        #"{"op":"migrate_note","id":"a","new_id":"new"}"#,
        ###"{"op":"split_note","from_id":"a","into":[{"id":"new","title":"t","summary":"s","tags":["t"],"sections":["## A"]},{"id":"b","title":"t","summary":"s","tags":["t"],"sections":["## B"]}]}"###,
        #"{"op":"restore","id":"new"}"#
    ])
    func unreadFileIsNotWrittenOver(operation: String) throws {
        // Given
        home.createNote(id: "a", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "new")
        #expect(home.apply(["op": "delete_note", "id": "new", "reason": "r"]).status == "ok")
        
        let file = try write("by hand\n", at: "cortex/new.md")
        
        // When
        let result = home.apply(try decode(operation))
        
        // Then
        #expect(result.status == "rejected")
        #expect(try String(contentsOf: file, encoding: .utf8) == "by hand\n")
    }
    
    @Test("a note is not split into itself", arguments: [true, false])
    func splitIntoItself(keep: Bool) throws {
        // Given
        home.createNote(id: "a", content: "## A\nx\n## B\ny\n")
        
        let before = try home.bodyText(of: "a")
        
        // When
        let result = home.apply([
            "op": "split_note", "from_id": "a", "remainder": ["keep": keep],
            "into": [
                ["id": "a", "title": "t", "summary": "s", "tags": ["t"], "sections": ["## A"]],
                ["id": "b", "title": "t", "summary": "s", "tags": ["t"], "sections": ["## B"]]
            ]
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(try home.bodyText(of: "a") == before)
    }
    
    @Test("a note in a folder that cannot be looked into is neither unknown nor gone")
    func shutFolder() throws {
        // Given
        home.createNote(id: "shut.a")
        home.createNote(id: "b")
        
        let folder = home.layout.cortexRoot.appendingPathComponent("shut").path
        
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // Then
        #expect(throws: NoteUnreadable.self) {
            try home.readScope { db in try home.notesService.get(db, ids: ["shut.a"], sessionId: nil) }
        }
        #expect(home.apply(["op": "delete_note", "id": "shut.a", "reason": "r"]).status == "rejected")
        #expect(home.apply(merge("shut.a", into: "b", content: "x")).status == "rejected")
    }
    
    @Test("no note is made while there is no cortex")
    func createWithoutCortex() throws {
        // Given
        try FileManager.default.removeItem(at: home.layout.cortexRoot)
        
        // When
        let result = home.createNote(id: "a")
        
        // Then
        #expect(result.status == "rejected")
        #expect(!FileManager.default.fileExists(atPath: home.layout.cortexRoot.path))
    }
    
    @Test("a note named by a number comes back from the trash")
    func restoreByNumber() {
        // Given
        home.createNote(id: "log.2026")
        #expect(home.apply(["op": "delete_note", "id": "log.2026", "reason": "r"]).status == "ok")
        
        // Then
        #expect(home.apply(["op": "restore", "id": "log.2026"]).status == "ok")
    }
    
    @Test("a text given as anything else is refused, and not taken for an empty one")
    func textOfAnotherType() throws {
        // Given
        home.createNote(id: "a")
        home.createNote(id: "b", content: "keep me\n")
        
        // Then
        #expect(home.apply(merge("a", into: "b", content: 5)).status == "rejected")
        #expect(home.apply(["op": "invalidate", "id": "a", "reason": 5]).status == "rejected")
        #expect(home.createNote(id: "c", fields: ["content": 5]).status == "rejected")
        #expect(try home.bodyText(of: "b").contains("keep me"))
    }
    
    @Test("an edit of one section leaves the characters of the others")
    func otherSectionsStay() throws {
        // Given
        let other = "## B\ntwo\u{2028}# two\u{0B}x\u{0C}y\u{85}z\n"
        
        home.createNote(id: "a", content: "## A\none\n" + other)
        
        // When
        let result = home.apply(["op": "patch_section", "id": "a", "section": "## A", "action": "append", "content": "more"])
        
        // Then
        #expect(result.status == "ok")
        #expect(try home.bodyText(of: "a").hasSuffix(other))
    }
    
    @Test("a tag is known as its file writes it, and is asked for by either name")
    func aliasInAFile() throws {
        // Given
        home.createNote(id: "a", tags: ["old"])
        #expect(home.apply(["op": "rename_tag", "from_tag": "old", "to_tag": "new", "add_alias": true]).status == "ok")
        
        let file = try write("---\ntitle: t\ntags: [old, own]\n---\n\nx\n", at: "cortex/b.md")
        
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        #expect(home.apply(["op": "set_frontmatter", "id": "b", "fields": ["title": "u"]]).status == "ok")
        
        // Then
        #expect(try String(contentsOf: file, encoding: .utf8).contains("tags: [old, own]"))
        for tag in ["old", "new"] {
            #expect(try home.readScope { db in try home.notesService.list(db, .init(tags: [tag])).map(\.id).sorted() } == ["a", "b"])
        }
    }
    
    @Test("a link to a file is replaced by the file that is written, and what it led to stays")
    func writingAtALink() throws {
        // Given
        let outside = try write("words\n", at: "outside/a.md")
        let link = home.layout.cortexRoot.appendingPathComponent("a.md")
        
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        #expect(home.apply(["op": "set_frontmatter", "id": "a", "fields": ["title": "t"]]).status == "ok")
        
        // Then
        #expect(try String(contentsOf: outside, encoding: .utf8) == "words\n")
        #expect(try String(contentsOf: link, encoding: .utf8).contains("title: t"))
    }
    
    @Test("no note is made below a link to a folder, and none is read there by its path")
    func belowALink() throws {
        // Given
        let outside = try write("words\n", at: "outside/a.md")
        
        try FileManager.default.createSymbolicLink(
            at: home.layout.cortexRoot.appendingPathComponent("dir"),
            withDestinationURL: outside.deletingLastPathComponent()
        )
        
        // When
        let made = home.createNote(id: "dir.n")
        let read = try home.write { database in
            try Indexer().reindexFiles(StoreTransaction(database), home.brain, filePaths: ["cortex/dir/a.md"])
        }
        
        // Then
        #expect(made.status != "ok")
        #expect(!FileManager.default.fileExists(atPath: outside.deletingLastPathComponent().appendingPathComponent("n.md").path))
        #expect(read.allSatisfy { outcome in if case .failure = outcome.result { true } else { false } })
    }
    
    @Test("a file is read by its path where the cortex is a link")
    func byPathThroughALinkedCortex() throws {
        // Given
        home.createNote(id: "a")
        
        let moved = home.url.appendingPathComponent("elsewhere")
        
        try FileManager.default.moveItem(at: home.layout.cortexRoot, to: moved)
        try FileManager.default.createSymbolicLink(at: home.layout.cortexRoot, withDestinationURL: moved)
        
        // When
        let read = try home.write { database in
            try Indexer().reindexFiles(StoreTransaction(database), home.brain, filePaths: ["cortex/a.md"])
        }
        
        // Then
        #expect(read.allSatisfy { outcome in if case .reindexed("a", _, _) = outcome.result { true } else { false } })
    }
    
    // MARK: - Private
    @discardableResult
    private func write(_ text: String, at path: String) throws -> URL {
        let file = home.url.appendingPathComponent(path)
        
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
        
        return file
    }
    
    private func decode(_ operation: String) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(operation.utf8)) as? [String: Any])
    }
    
    private func merge(_ from: String, into: String, content: Any) -> [String: Any] {
        ["op": "merge_notes", "into_id": into, "from_ids": [from], "merged_content": content, "summary": "s", "tags": ["t"]]
    }
}
