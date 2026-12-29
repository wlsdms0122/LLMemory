//
//  LintDismissalTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

@testable import LLMemory
import Testing

@Suite("LintDismissal Tests", .serialized)
struct LintDismissalTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a kept finding is quiet until its note has outgrown it, and can still be asked for")
    func keptFindingIsQuietUntilItsNoteGrows() throws {
        // Given
        try createOversized("harbor")
        
        #expect(try subjects(of: "note-oversized") == ["harbor"])
        
        // When
        let kept = home.apply(["op": "dismiss_candidate", "id": "harbor", "kind": "lint:note-oversized"])
        
        // Then
        #expect(kept.status == "ok", "\(kept.error)")
        #expect(try subjects(of: "note-oversized").isEmpty)
        #expect(try subjects(of: "note-oversized", includeDismissed: true) == ["harbor"])
        
        // When
        let grown = home.apply([
            "op": "patch_section", "id": "harbor", "section": "## A",
            "action": "append", "content": Self.words(1_500)
        ])
        
        // Then
        #expect(grown.status == "ok", "\(grown.error)")
        #expect(try subjects(of: "note-oversized") == ["harbor"])
    }
    
    @Test("a flag that the same request takes off is not named as one that is left")
    func resolvedFlagIsNotNamed() {
        // Given
        home.createNote(id: "harbor")
        #expect(home.apply(["op": "flag", "id": "harbor", "kind": "reconsolidate", "reason": "look again"]).status == "ok")
        
        // When
        let result = home.apply([
            ["op": "dismiss_candidate", "id": "harbor", "kind": "costly"],
            ["op": "resolve_flag", "id": "harbor", "kind": "reconsolidate"]
        ])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(result.standingFlags.isEmpty)
    }
    
    @Test("a finding of a rule over the corpus is kept by the note it names")
    func findingOverTheCorpusIsKeptByItsNote() throws {
        // Given
        for suffix in ["one", "two", "three"] { home.createNote(id: "harbor-lamp-\(suffix)") }
        
        #expect(try subjects(of: "gist-missing") == ["harbor-lamp-one"])
        
        // When
        let result = home.apply(["op": "dismiss_candidate", "id": "harbor-lamp-one", "kind": "lint:gist-missing"])
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try subjects(of: "gist-missing").isEmpty)
    }
    
    @Test("a finding that an earlier operation of the request mended is not kept")
    func findingMendedInTheSameRequestIsNotKept() throws {
        // Given
        try createOversized("harbor")
        
        // When
        let result = home.apply([
            ["op": "patch_section", "id": "harbor", "section": "## A", "action": "replace", "content": "short"],
            ["op": "dismiss_candidate", "id": "harbor", "kind": "lint:note-oversized"]
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.rejectedIndex == 1)
    }
    
    @Test("of several findings of one code, only the one that is named is kept")
    func oneOfSeveralFindingsIsKept() throws {
        // Given
        home.createNote(id: "lamp-east")
        home.createNote(id: "lamp-west")
        home.createNote(id: "harbor", content: "## A\nsee `lamp-easx` and `lamp-wesx`\n")
        
        #expect(try messages(of: "dangling-note-ref").count == 2)
        
        // When
        let unnamed = home.apply(["op": "dismiss_candidate", "id": "harbor", "kind": "lint:dangling-note-ref"])
        let named = home.apply([
            "op": "dismiss_candidate", "id": "harbor", "kind": "lint:dangling-note-ref", "finding": "lamp-easx"
        ])
        
        // Then
        let left = try messages(of: "dangling-note-ref")
        
        #expect(unnamed.status == "rejected")
        #expect(named.status == "ok", "\(named.error)")
        #expect(left.count == 1)
        #expect(left.first?.contains("lamp-wesx") == true)
    }
    
    @Test("a name that no finding has is refused")
    func unmatchedNameIsRefused() throws {
        // Given
        try createOversized("harbor")
        
        // When
        let result = home.apply([
            "op": "dismiss_candidate", "id": "harbor", "kind": "lint:note-oversized", "finding": "no such phrase"
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("no such phrase"), "\(result.error)")
    }
    
    @Test("an error is not kept, and the refusal says that it is one")
    func errorIsNotKept() {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": "dismiss_candidate", "id": "harbor", "kind": "lint:fence-unclosed"])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("is an error"), "\(result.error)")
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func words(_ count: Int) -> String {
        Array(repeating: "word", count: count).joined(separator: " ")
    }
    
    private func createOversized(_ id: String) throws {
        home.createNote(id: id, content: "## A\n\(Self.words(2_500))\n")
        
        try home.write { database in
            try ReadingLedger(home.brain).add(StoreTransaction(database), id, words: 2_500, at: home.now)
        }
    }
    
    private func lint(code: String, includeDismissed: Bool = false) throws -> [LintIssue] {
        try home.readScope { db in
            try home.lintScanner
                .scan(db, id: nil, code: code, severity: nil, limit: nil, includeDismissed: includeDismissed)
        }
    }
    
    private func subjects(of code: String, includeDismissed: Bool = false) throws -> [String] {
        try lint(code: code, includeDismissed: includeDismissed).map(\.target.subject)
    }
    
    private func messages(of code: String) throws -> [String] {
        try lint(code: code).map(\.message)
    }
}
