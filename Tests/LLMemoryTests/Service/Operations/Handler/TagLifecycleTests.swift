//
//  TagLifecycleTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

/// A tag is in each note's rows and in its frontmatter. Renaming one has to reach both, and the alias trail has to stay
/// usable afterwards.
@Suite("TagLifecycle Tests", .serialized)
struct TagLifecycleTests {
    // MARK: - Property
    private let home: MemoryHome
    private let lifecycle: NoteLifecycle
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        lifecycle = NoteLifecycle(home)
    }
    
    // MARK: - Test
    @Test("renaming a tag updates the rows and every note's frontmatter")
    func renameTagUpdatesDatabaseAndFiles() throws {
        // Given
        lifecycle.create("tdb-rt1", tags: ["tdbtag-old", "shared"])
        lifecycle.create("tdb-rt2", tags: ["tdbtag-old"])
        
        // When
        let result = home.apply(["op": "rename_tag", "from_tag": "tdbtag-old", "to_tag": "tdbtag-new"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try lifecycle.tagUseCount("tdbtag-old") == 0)
        #expect(try lifecycle.tagUseCount("tdbtag-new") == 2)
        
        for noteId in ["tdb-rt1", "tdb-rt2"] {
            let tags = try lifecycle.frontmatterTags(of: noteId)
            
            #expect(!tags.contains("tdbtag-old"), "the file still spells the old tag")
            #expect(tags.contains("tdbtag-new"))
        }
    }
    
    @Test("renaming again carries the earlier alias forward, and never leaves a self-alias behind")
    func reRenamePreservesInboundAliases() throws {
        // Given
        lifecycle.create("tdb-ra1", tags: ["tag-a"])
        
        #expect(home.apply([
            "op": "rename_tag", "from_tag": "tag-a", "to_tag": "tag-b", "add_alias": true
        ]).status == "ok")
        
        // When
        #expect(home.apply([
            "op": "rename_tag", "from_tag": "tag-b", "to_tag": "tag-c", "add_alias": true
        ]).status == "ok")
        
        // Then
        #expect(try lifecycle.canonical(ofAlias: "tag-a") == "tag-c",
            "the a→b alias must follow b→c")
        #expect(try lifecycle.canonical(ofAlias: "tag-b") == "tag-c")
        
        // When — renamed back to the original spelling.
        #expect(home.apply([
            "op": "rename_tag", "from_tag": "tag-c", "to_tag": "tag-a", "add_alias": true
        ]).status == "ok")
        
        // Then
        let selfAliases = try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM tag_aliases WHERE alias = canonical") ?? 0
        }
        
        #expect(selfAliases == 0, "a tag must not end up as an alias of itself")
    }
    
    @Test("a tag that only an earlier name stands for can be renamed, and one of no note and no alias cannot")
    func renamesATagKeptByItsAlias() throws {
        // Given
        lifecycle.create("harbor", tags: ["tag-a"])
        for operation in [
            ["op": "rename_tag", "from_tag": "tag-a", "to_tag": "tag-b", "add_alias": true],
            ["op": "delete_note", "id": "harbor", "reason": "test"]
        ] as [[String: Any]] {
            #expect(home.apply(operation).status == "ok")
        }
        
        // When
        let kept = home.apply(["op": "rename_tag", "from_tag": "tag-b", "to_tag": "tag-c"])
        let gone = home.apply(["op": "rename_tag", "from_tag": "tag-b", "to_tag": "tag-d"])
        
        // Then
        #expect(kept.status == "ok", "\(kept.error)")
        #expect(try lifecycle.canonical(ofAlias: "tag-a") == "tag-c")
        #expect(gone.error.contains("unknown from_tag"), "\(gone.error)")
    }
    
    @Test("renaming onto a spelling that already aliases something else is refused")
    func renameOntoForeignAliasRejected() {
        // Given
        lifecycle.create("tdb-fa1", tags: ["tag-x"])
        lifecycle.create("tdb-fa2", tags: ["tag-f"])
        
        #expect(home.apply([
            "op": "rename_tag", "from_tag": "tag-x", "to_tag": "tag-x2", "add_alias": true
        ]).status == "ok")
        
        // When
        let result = home.apply(["op": "rename_tag", "from_tag": "tag-f", "to_tag": "tag-x"])
        
        // Then
        #expect(result.status != "ok", "'tag-x' now means 'tag-x2' — got \(result.status)")
        #expect(result.error.contains("alias of"), "the reason must reach the caller: \(result.error)")
    }
    
    @Test("creating a note with an aliased tag converges the file on the canonical spelling")
    func createWithAliasTagConvergesFileToCanonical() throws {
        // Given
        lifecycle.create("tdb-nt1", tags: ["oldspell"])
        
        #expect(home.apply([
            "op": "rename_tag", "from_tag": "oldspell", "to_tag": "newspell", "add_alias": true
        ]).status == "ok")
        
        // When — a new note is written with the retired spelling.
        lifecycle.create("tdb-nt2", tags: ["oldspell"])
        
        // Then
        let fileTags = try lifecycle.frontmatterTags(of: "tdb-nt2")
        let rowTags = try lifecycle.tags(of: "tdb-nt2")
        
        #expect(fileTags.contains("newspell"), "the file must converge on the canonical tag — got \(fileTags)")
        #expect(!fileTags.contains("oldspell"), "the alias spelling must not persist in the file")
        #expect(rowTags.contains("newspell"))
        #expect(!rowTags.contains("oldspell"), "the rows and the file must agree")
    }
    
    // MARK: - Public
    // MARK: - Private
}
