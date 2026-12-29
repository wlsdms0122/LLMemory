//
//  NoteFileOperationTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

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
        #"[{"op":"create_note","id":"new","title":"t","summary":"s","tags":["t"],"content":"x"}]"#,
        ###"[{"op":"split_note","from_id":"a","into":[{"id":"new","title":"t","summary":"s","tags":["t"],"sections":["## A"]},{"id":"b","title":"t","summary":"s","tags":["t"],"sections":["## B"]}]}]"###,
        #"[{"op":"restore","id":"new"}]"#
    ])
    func unreadFileIsNotWrittenOver(operations: String) throws {
        // Given
        home.createNote(id: "a", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "new")
        #expect(home.apply(["op": "delete_note", "id": "new", "reason": "r"]).status == "ok")
        
        let file = try write("by hand\n", at: "cortex/new.md")
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "rejected")
        #expect(try String(contentsOf: file, encoding: .utf8) == "by hand\n")
    }
    
    @Test("a note in a folder that cannot be looked into is neither unknown nor gone")
    func shutFolder() throws {
        // Given
        home.createNote(id: "shut.a")
        home.createNote(id: "b")
        
        let folder = home.layout.cortexRoot.appendingPathComponent("shut").path
        
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // When
        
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
        
        // When
        
        // Then
        #expect(home.apply(["op": "restore", "id": "log.2026"]).status == "ok")
    }
    
    @Test("a text given as anything else is refused, and not taken for an empty one")
    func textOfAnotherType() throws {
        // Given
        home.createNote(id: "a")
        home.createNote(id: "b", content: "keep me\n")
        
        // When
        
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
        #expect(read.count == 1)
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
        #expect(read.count == 1)
        #expect(read.allSatisfy { outcome in if case .reindexed("a", _, _) = outcome.result { true } else { false } })
    }
    
    @Test("a request sees what its earlier operations did", arguments: [
        ###"[{"op":"delete_note","id":"a","reason":"r"},{"op":"create_note","id":"a","title":"t","summary":"s","tags":["t"],"content":"x"}]"###,
        ###"[{"op":"migrate_note","id":"a","new_id":"b"},{"op":"create_note","id":"a","title":"t","summary":"s","tags":["t"],"content":"x"}]"###,
        ###"[{"op":"delete_note","id":"c","reason":"r"},{"op":"migrate_note","id":"a","new_id":"c"}]"###,
        ###"[{"op":"create_note","id":"k","title":"t","summary":"s","tags":["t"],"content":"x","locked":true},{"op":"flag","id":"k","kind":"reconsolidate","reason":"r"}]"###
    ])
    func laterSeesEarlier(operations: String) async throws {
        // Given
        home.createNote(id: "a")
        home.createNote(id: "c")
        
        let payload = try home.operations(operations)
        
        // When
        
        // Then
        #expect(try await home.dryRun(payload).status == "ok")
        #expect(home.apply(payload).status == "ok")
        #expect(try home.verify(level: .l2).ok)
    }
    
    @Test("what an earlier operation took away is not there for a later one", arguments: [
        ###"[{"op":"migrate_note","id":"a","new_id":"b"},{"op":"set_frontmatter","id":"a","fields":{"title":"x"}}]"###,
        ###"[{"op":"delete_note","id":"a","reason":"r"},{"op":"delete_note","id":"a","reason":"r"}]"###
    ])
    func laterMissesWhatIsGone(operations: String) async throws {
        // Given
        home.createNote(id: "a")
        
        let payload = try home.operations(operations)
        
        // When
        
        // Then
        #expect(try await home.dryRun(payload).status == "rejected")
        #expect(home.apply(payload).status == "rejected")
    }
    
    @Test("an operation is refused after another in one request as it is in a request of its own", arguments: [
        ###"[{"op":"set_frontmatter","id":"a","fields":{"priority":"eager"}},{"op":"invalidate","id":"a","reason":"r"}]"###,
        ###"[{"op":"migrate_note","id":"a","new_id":"b"},{"op":"delete_note","id":"b","reason":"r"}]"###,
        ###"[{"op":"rename_tag","from_tag":"x","to_tag":"y"},{"op":"rename_tag","from_tag":"x","to_tag":"z"}]"###
    ])
    func refusedAsAlone(operations: String) throws {
        // Given
        home.createNote(id: "a", tags: ["x"])
        home.createNote(id: "c", tags: ["x"], content: "see [[a]]\n")
        
        let before = try home.bodyText(of: "a")
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.rejectedIndex == 1)
        #expect(try home.bodyText(of: "a") == before)
    }
    
    @Test("an operation is done after another in one request as it is in a request of its own", arguments: [
        ###"[{"op":"delete_note","id":"a","reason":"r"},{"op":"restore","id":"a"}]"###,
        ###"[{"op":"delete_note","id":"c","reason":"r"},{"op":"delete_note","id":"cited","reason":"r"}]"###,
        ###"[{"op":"set_frontmatter","id":"a","fields":{"tags":["y"]}},{"op":"rename_tag","from_tag":"y","to_tag":"z"}]"###
    ])
    func doneAsAlone(operations: String) throws {
        // Given
        home.createNote(id: "a", tags: ["x"])
        home.createNote(id: "cited")
        home.createNote(id: "c", content: "see [[cited]]\n")
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.verify(level: .l2).ok)
    }
    
    @Test("a dry run gives the answer applying would, and changes nothing where the cortex is a link either", arguments: [
        ###"[{"op":"rename_section","id":"a","section":"## None","new_title":"x"}]"###,
        ###"[{"op":"rename_section","id":"a","section":"## A","new_title":"x"},{"op":"delete_note","id":"c","reason":"r"}]"###
    ])
    func dryRunAnswersAsApplying(operations: String) async throws {
        // Given
        home.createNote(id: "a")
        home.createNote(id: "c")
        
        let moved = home.url.appendingPathComponent("elsewhere")
        let payload = try home.operations(operations)
        
        try FileManager.default.moveItem(at: home.layout.cortexRoot, to: moved)
        try FileManager.default.createSymbolicLink(at: home.layout.cortexRoot, withDestinationURL: moved)
        
        let before = try ["a", "c"].map { id in try home.bodyText(of: id) }
        
        // When
        let dryRun = try await home.dryRun(payload)
        let after = try ["a", "c"].map { id in try home.bodyText(of: id) }
        let applied = home.apply(payload)
        
        // Then
        #expect(after == before)
        #expect(dryRun.status == applied.status)
        #expect((dryRun.error ?? "") == applied.error)
        #expect(dryRun.rejectedIndex == applied.rejectedIndex)
    }
    
    @Test("a note that came to be locked in the same request is changed by nothing after it", arguments: [
        ###"[{"op":"create_note","id":"k","title":"t","summary":"s","tags":["t"],"content":"see [[a]]","locked":true},{"op":"migrate_note","id":"a","new_id":"z"}]"###,
        ###"[{"op":"create_note","id":"k","title":"t","summary":"s","tags":["x"],"content":"x","locked":true},{"op":"rename_tag","from_tag":"x","to_tag":"y"}]"###
    ])
    func lockedInTheRequest(operations: String) throws {
        // Given
        home.createNote(id: "a", tags: ["x"])
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("locked"))
        #expect(result.recoveryFailed.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: home.layout.file(forId: "k").path))
    }
    
    @Test("a dry run finds a note locked in the same request, in every field that names one", arguments: [
        ###"{"op":"relocate_section","from_id":"a","to_id":"k","section":"## A"}"###,
        ###"{"op":"merge_notes","into_id":"a","from_ids":["k"],"merged_content":"x","summary":"s","tags":["t"]}"###
    ])
    func dryRunFindsTheLock(operation: String) async throws {
        // Given
        home.createNote(id: "a", content: "## A\nx\n## B\ny\n")
        
        // When
        let result = try await home.dryRun(try home.operations(###"""
            [{"op":"create_note","id":"k","title":"t","summary":"s","tags":["t"],"content":"x","locked":true},\###(operation)]
            """###))
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error?.contains("locked") == true, "\(result.error ?? "")")
    }
    
    @Test("a request that is not kept leaves every file as it was")
    func undone() throws {
        // Given
        let outside = try write("words\n", at: "outside/l.md")
        let link = home.layout.cortexRoot.appendingPathComponent("l.md")
        let plain = try write("\u{FEFF}---\r\ntitle: t\r\n---\r\nwords\r\n", at: "cortex/p.md")
        let contents = try Data(contentsOf: plain)
        
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: plain.path)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        let result = home.apply(try home.operations(###"""
            [{"op":"set_frontmatter","id":"l","fields":{"title":"x"}},{"op":"set_frontmatter","id":"p","fields":{"title":"x"}},
             {"op":"create_note","id":"tmp","title":"t","summary":"s","tags":["t"],"content":"x"},{"op":"delete_note","id":"tmp","reason":"r"},
             {"op":"patch_section","id":"p","section":"## None","action":"append","content":"x"}]
            """###))
        
        // Then
        let attributes = try FileManager.default.attributesOfItem(atPath: plain.path)
        
        #expect(result.status == "rejected")
        #expect(result.recoveryFailed.isEmpty)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == outside.path)
        #expect(try Data(contentsOf: plain) == contents)
        #expect(attributes[.posixPermissions] as? Int == 0o600)
        #expect(!FileManager.default.fileExists(atPath: home.layout.trash.appendingPathComponent("tmp.md").path))
    }
    
    @Test("a request that a folder refuses to be written loses no note there")
    func refusedByTheFolder() async throws {
        // Given
        home.createNote(id: "garden.a")
        home.createNote(id: "sea.b")
        
        let folder = home.layout.cortexRoot.appendingPathComponent("sea")
        let before = try ["garden.a", "sea.b"].map { id in try home.bodyText(of: id) }
        
        // When
        let result = try await FileManager.default.refusingNewFiles(in: folder) {
            home.apply(["garden.a", "sea.b"].map { id in
                ["op": "set_frontmatter", "id": id, "fields": ["title": "x"]]
            })
        }
        
        // Then
        #expect(result.status == "failed")
        #expect(result.operationResults.isEmpty, "the first was carried out, but it was taken back")
        #expect(result.recoveryFailed.isEmpty)
        #expect(try ["garden.a", "sea.b"].map { id in try home.bodyText(of: id) } == before)
    }
    
    @Test("what a dry run cannot be kept to is found by it", arguments: [
        ###"[{"op":"set_frontmatter","id":"gone","fields":{"title":"x"}}]"###,
        ###"[{"op":"migrate_note","id":"cited","new_id":"z"}]"###,
        ###"[{"op":"create_note","id":"dir.n","title":"t","summary":"s","tags":["t"],"content":"x"}]"###,
        ###"[{"op":"rename_section","id":"cited","section":"## A","new_title":5}]"###,
        ###"[{"op":"rename_section","id":"cited","section":"## A","new_title":"B\n## C"}]"###,
        ###"[{"op":"rename_tag","to_tag":"y"}]"###,
        ###"[{"op":"split_note","from_id":"cited","into":[{"id":5},{"id":"b"}]}]"###
    ])
    func dryRunFinds(operations: String) async throws {
        // Given
        home.createNote(id: "cited")
        home.createNote(id: "gone", content: "[[cited]]\n")
        
        let outside = try write("words\n", at: "outside/a.md")
        
        try FileManager.default.removeItem(at: home.layout.file(forId: "gone"))
        try FileManager.default.createSymbolicLink(
            at: home.layout.cortexRoot.appendingPathComponent("dir"),
            withDestinationURL: outside.deletingLastPathComponent()
        )
        
        let payload = try home.operations(operations)
        
        // When
        
        // Then
        #expect(try await home.dryRun(payload).status == "rejected")
        #expect(home.apply(payload).status == "rejected")
    }
    
    @Test("a long list of sources reads back")
    func longSource() throws {
        // Given
        let sources = (0 ..< 5_000).map { index in "https://example.com/some/long/path/\(index)" }
        
        // When
        #expect(home.createNote(id: "a", fields: ["source": sources]).status == "ok")
        
        // Then
        #expect(try NoteFile().requireNote(at: home.layout.file(forId: "a")).document.source == sources)
    }
    
    @Test("a mark of byte order inside a file is a character to an operation too")
    func byteOrderMarkStays() throws {
        // Given
        let file = try write("\u{FEFF}\u{FEFF}words\n", at: "cortex/a.md")
        
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        #expect(home.apply(["op": "set_frontmatter", "id": "a", "fields": ["title": "t"]]).status == "ok")
        
        // Then
        #expect(try NoteFile().requireNote(at: file).body == "\u{FEFF}words\n")
    }
    
    // MARK: - Public
    // MARK: - Private
    @discardableResult
    private func write(_ text: String, at path: String) throws -> URL {
        let file = home.url.appendingPathComponent(path)
        
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
        
        return file
    }
    
    private func merge(_ from: String, into: String, content: Any) -> [String: Any] {
        ["op": "merge_notes", "into_id": into, "from_ids": [from], "merged_content": content, "summary": "s", "tags": ["t"]]
    }
}
