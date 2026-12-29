//
//  TransactionTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Transaction Tests", .serialized)
struct TransactionTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a request with no operations is rejected")
    func emptyOperationsRejected() {
        // Given
        
        // When
        let result = home.apply([[String: Any]]())
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("ops must be non-empty list"))
    }
    
    @Test("an unknown operation is rejected, and its position is given")
    func unknownOperationRejectedWithIndex() {
        // Given
        
        // When
        let result = home.apply([createOperation(id: "harbor"), ["op": "no_such_op"]])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.rejectedIndex == 1)
    }
    
    @Test("creating a note writes the file and reports the id it created")
    func createNoteSucceeds() {
        // Given
        
        // When
        let result = home.createNote(id: "tx-create-1")
        
        // Then
        #expect(result.status == "ok")
        #expect(result.operationResults.count == 1)
        #expect(result.operationResults[0].ids == ["tx-create-1"])
        #expect(FileManager.default.fileExists(atPath: noteFile("tx-create-1").path))
    }
    
    @Test("dry-run validates without writing anything to disk")
    func dryRunDoesNotPersist() async throws {
        // Given
        
        // When
        let result = try await home.dryRun([createOperation(id: "tx-dry-1")])
        
        // Then
        #expect(result.status == "ok")
        #expect(!FileManager.default.fileExists(atPath: noteFile("tx-dry-1").path))
    }
    
    @Test("a later op sees the section an earlier op in the same batch created")
    func stagedSectionIsVisibleToTheNextOperation() async throws {
        // Given
        #expect(home.createNote(id: "tx-staged-1", content: "## A\nbody\n").status == "ok")
        
        let staged: [[String: Any]] = [
            [
                "op": "patch_section", "id": "tx-staged-1", "section": "## A",
                "action": "append", "subtree": true, "content": "## B\nnew\n"
            ],
            patchOperation(id: "tx-staged-1", section: "## B", content: "- tail")
        ]
        
        // When
        
        // Then
        #expect(try await home.dryRun(staged).status == "ok")
        #expect(home.apply(staged).status == "ok")
    }
    
    @Test("a database-only op earlier in the batch does not suppress the section check")
    func databaseOperationDoesNotSuppressSectionCheck() async throws {
        // Given
        #expect(home.createNote(id: "tx-dbo-1", content: "## A\nbody\n").status == "ok")
        
        // When
        let result = try await home.dryRun([
            [
                "op": "flag", "id": "tx-dbo-1", "kind": "reconsolidate",
                "reason": "probe"
            ],
            patchOperation(id: "tx-dbo-1", section: "## NOPE")
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect((result.error ?? "").contains("section not found"))
    }
    
    @Test("a bad target later in a same-note chain is caught at dry-run, not at apply")
    func sameNoteChainWithBadSecondTargetRejectedAtDryRun() async throws {
        // Given
        #expect(home.createNote(id: "tx-chn-1", content: "## A\nbody\n").status == "ok")
        
        // When
        let result = try await home.dryRun([
            patchOperation(id: "tx-chn-1", section: "## A", content: "- fine"),
            patchOperation(id: "tx-chn-1", section: "## NOPE")
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect((result.error ?? "").contains("section not found"))
    }
    
    @Test("dry-run simulates a create the next op patches, and still catches a bad target")
    func createThenPatchChainSimulated() async throws {
        // Given
        let create = createOperation(id: "tx-cp-1")
        
        // When
        let good = try await home.dryRun([create, patchOperation(id: "tx-cp-1", section: "## A", content: "- ok")])
        let bad = try await home.dryRun([create, patchOperation(id: "tx-cp-1", section: "## NOPE")])
        
        // Then
        #expect(good.status == "ok", "the created note must be visible to the patch that follows it")
        #expect(bad.status == "rejected")
        #expect((bad.error ?? "").contains("section not found"))
    }
    
    @Test("a request that ends a note says what still cites it, as its dry run does", arguments: [
        ###"[{"op":"merge_notes","into_id":"garden.b","from_ids":["garden.a"],"merged_content":"x","summary":"s","tags":["t"]}]"###,
        ###"[{"op":"split_note","from_id":"garden.a","into":[{"id":"garden.x","title":"t","summary":"s","tags":["t"],"sections":["## A"]},{"id":"garden.y","title":"t","summary":"s","tags":["t"],"sections":["## B"]}]}]"###,
        ###"[{"op":"delete_note","id":"garden.a","reason":"r","force":true}]"###
    ])
    func endedNoteIsStillCited(operations: String) async throws {
        // Given
        home.createNote(id: "garden.a", content: "## A\nx\n## B\ny\n")
        home.createNote(id: "garden.b")
        home.createNote(id: "garden.citing", content: "## A\nsee `garden.a`\n")
        
        let mended = try home.operations(operations) + home.operations(
            ###"[{"op":"patch_section","id":"garden.citing","section":"## A","action":"replace","content":"see nothing"}]"###
        )
        
        // When
        let mending = try await home.dryRun(mended)
        let dryRun = try await home.dryRun(home.operations(operations))
        let applied = home.apply(try home.operations(operations))
        
        // Then
        #expect(applied.status == "ok", "\(applied.error)")
        #expect(applied.danglingCitations == [DanglingCitation(id: "garden.citing", cites: "garden.a")])
        #expect(dryRun.danglingCitations == applied.danglingCitations)
        #expect(mending.status == "ok", "\(mending.error ?? "")")
        #expect(mending.danglingCitations.isEmpty)
    }
    
    @Test("a section that goes with the one above it is told of, and one that the new text has is not")
    func sectionsTakenOutTogether() async throws {
        // Given
        home.createNote(id: "garden.a", content: "# T\n## A\nx\n### Kept\ny\n### Lost\nz\n#### Deep\nw\n## B\nv\n")
        
        let replacement: [String: Any] = [
            "op": "patch_section", "id": "garden.a", "section": "## A", "action": "replace", "content": "new\n### Kept\ny",
            "subtree": true
        ]
        let removal: [String: Any] = [
            "op": "patch_section", "id": "garden.a", "section": "# T > ## A", "action": "remove", "subtree": true
        ]
        
        // When
        let ownText = try await home.dryRun([
            ["op": "patch_section", "id": "garden.a", "section": "## A", "action": "replace", "content": "new"]
        ])
        let dryRun = try await home.dryRun([replacement])
        let applied = home.apply([replacement])
        let removed = home.apply([removal])
        
        // Then
        #expect(ownText.status == "ok")
        #expect(ownText.removedSections.isEmpty)
        #expect(applied.status == "ok", "\(applied.error)")
        #expect(applied.removedSections == [
            RemovedSection(id: "garden.a", section: "# T > ## A > ### Lost"),
            RemovedSection(id: "garden.a", section: "# T > ## A > ### Lost > #### Deep")
        ])
        #expect(dryRun.removedSections == applied.removedSections)
        #expect(removed.removedSections == [RemovedSection(id: "garden.a", section: "# T > ## A > ### Kept")])
    }
    
    @Test("what no child of a split took is told of, unless the note stays to keep it")
    func sectionsNoChildTook() async throws {
        // Given
        home.createNote(id: "garden.a", content: "before\n# T\n## A\nx\n## B\ny\n## C\nown\n### D\nz\n### E\nw\n")
        
        let children = ####""into":[{"id":"garden.x","title":"t","summary":"s","tags":["t"],"sections":["## A"]},{"id":"garden.y","title":"t","summary":"s","tags":["t"],"sections":["## B","### D"]}]"####
        
        // When
        let kept = try await home.dryRun(
            home.operations(#"[{"op":"split_note","from_id":"garden.a",\#(children),"remainder":{"keep":true}}]"#)
        )
        let applied = home.apply(try home.operations(#"[{"op":"split_note","from_id":"garden.a",\#(children)}]"#))
        
        // Then
        #expect(kept.status == "ok", "\(kept.error ?? "")")
        #expect(kept.removedSections.isEmpty)
        #expect(applied.status == "ok", "\(applied.error)")
        #expect(applied.removedSections.map(\.section) == ["(preamble)", "# T > ## C", "# T > ## C > ### E"])
    }
    
    @Test("a note that ends under the name the same request gave it is told of as still cited")
    func renamedAndEndedNoteIsStillCited() async throws {
        // Given
        home.createNote(id: "garden.a")
        home.createNote(id: "garden.citing", content: "## A\nsee `garden.a`\n")
        
        let operations: [[String: Any]] = [
            ["op": "migrate_note", "id": "garden.a", "new_id": "garden.z"],
            ["op": "delete_note", "id": "garden.z", "reason": "r", "force": true]
        ]
        
        // When
        let dryRun = try await home.dryRun(operations)
        let applied = home.apply(operations)
        
        // Then
        #expect(applied.status == "ok", "\(applied.error)")
        #expect(applied.danglingCitations == [DanglingCitation(id: "garden.citing", cites: "garden.z")])
        #expect(dryRun.danglingCitations == applied.danglingCitations)
    }
    
    @Test("a note that was away already is told of as still cited when it ends")
    func awayNoteThatEndsIsStillCited() throws {
        // Given
        home.createNote(id: "garden.a")
        home.createNote(id: "garden.citing", content: "## A\nsee `garden.a`\n")
        try FileManager.default.removeItem(at: home.indexedPath(of: "garden.a"))
        _ = try Indexer().buildLocked(home.connection(), home.brain)
        
        // When
        let applied = home.apply(["op": "delete_note", "id": "garden.a", "reason": "r", "force": true])
        
        // Then
        #expect(applied.status == "ok", "\(applied.error)")
        #expect(applied.danglingCitations == [DanglingCitation(id: "garden.citing", cites: "garden.a")])
    }
    
    @Test("a note is not made over one that the same request restored")
    func createAfterRestoreIsRejected() {
        // Given
        home.createNote(id: "harbor")
        #expect(home.apply(["op": "delete_note", "id": "harbor", "reason": "test"]).status == "ok")
        
        // When
        let result = home.apply([["op": "restore", "id": "harbor"], createOperation(id: "harbor")])
        
        // Then
        #expect(result.status == "rejected")
    }
    
    @Test("a note that the same request restored can be patched")
    func patchAfterRestoreSucceeds() throws {
        // Given
        home.createNote(id: "harbor")
        #expect(home.apply(["op": "delete_note", "id": "harbor", "reason": "test"]).status == "ok")
        
        // When
        let result = home.apply([
            ["op": "restore", "id": "harbor"],
            patchOperation(id: "harbor", section: "## A", content: "appended")
        ])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.bodyText(of: "harbor").contains("appended"))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func noteFile(_ id: String) -> URL {
        home.layout.notes.appendingPathComponent("\(id).md")
    }
    
    private func createOperation(id: String) -> [String: Any] {
        [
            "op": "create_note", "id": id, "title": "title",
            "summary": "summary", "tags": ["flow"], "content": "## A\nbody\n"
        ]
    }
    
    private func patchOperation(id: String, section: String, content: String = "- x") -> [String: Any] {
        ["op": "patch_section", "id": id, "section": section, "action": "append", "content": content]
    }
}
