//
//  BudgetGetTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("BudgetGet Tests", .serialized)
struct BudgetGetTests {
    // MARK: - Property
    private let home: MemoryHome
    private let body = """
        preamble words here
        ## A
        one two three four five
        ### A1
        six seven
        ## B
        eight nine ten
        ## C
        eleven twelve
        """
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a budget cut lands on a section boundary and keeps a prefix, never a half sentence")
    func budgetCutsAtTopLevelBoundaryPrefixOnly() throws {
        // Given
        
        // When
        let (_, cut) = try open(body, budget: 15)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.shownSections.map { section in section.path } == ["## A"])
        #expect(cut.omitted.map { section in section.path } == ["## B", "## C"])
        #expect(cut.shown.contains("six seven"))
        #expect(!cut.shown.contains("eight"))
        #expect(!cut.shown.contains("eleven"))
        #expect(cut.shownWords < cut.totalWords)
    }
    
    @Test("a budget smaller than the first line gives that line and nothing more")
    func budgetSmallerThanTheFirstLine() throws {
        // Given
        
        // When
        let (_, cut) = try open(body, budget: 1)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.truncatedWithin == "(preamble)")
        #expect(cut.shownSections.isEmpty)
        #expect(cut.omitted.map { section in section.path } == ["## A", "## B", "## C"])
        #expect(cut.shownWords == 3)
        #expect(!cut.shown.contains("one two"))
    }
    
    @Test("a first unit too large to fit is cut by line, and the cut is named rather than hidden")
    func budgetHugeFirstUnitAfterEmptyHeadIsLineCutAndNamed() throws {
        // Given
        let big = "## A\n" + Array(repeating: "w1 w2 w3 w4 w5", count: 20).joined(separator: "\n")
            + "\n## B\ntail words\n"
        
        // When
        let (_, cut) = try open(big, budget: 10)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.truncatedWithin == "## A")
        #expect(cut.omitted.map { section in section.path } == ["## B"])
        #expect(cut.shownWords <= 10)
        #expect(cut.shown.hasPrefix("## A"))
    }
    
    @Test("a budget wider than the note returns it whole, with nothing marked as omitted")
    func budgetLargeEnoughIsNotTruncated() throws {
        // Given
        
        // When
        let (note, cut) = try open(body, budget: 10_000)
        
        // Then
        #expect(!cut.truncated)
        #expect(cut.omitted.isEmpty)
        #expect(cut.shown == note.body)
        #expect(cut.shownWords == cut.totalWords)
    }
    
    @Test("a note wrapped in one heading is cut by its children, not shipped as one unit")
    func singletonWrapperDescendsToChildrenAsCutUnits() throws {
        // Given
        let wrapped = """
            intro word
            # History
            wrapper direct content
            ## 2026-07-01
            one two three four five six
            ## 2026-07-02
            seven eight nine ten
            ## 2026-07-03
            eleven twelve
            """
        
        // When
        let (_, cut) = try open(wrapped, budget: 16)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.shownSections.map { section in section.path } == ["# History > ## 2026-07-01"])
        #expect(cut.omitted.map { section in section.path } ==
            ["# History > ## 2026-07-02", "# History > ## 2026-07-03"])
        #expect(cut.shown.contains("wrapper direct content"))
        #expect(cut.shown.contains("six"))
        #expect(!cut.shown.contains("seven"))
        
        let (_, slices, _) = try home.readScope { db in
            try home.notesService.getSections(db, id: "harbor", sections: [cut.omitted[0].path], sessionId: nil)
        }
        
        #expect(slices[0].text.contains("seven eight"))
    }
    
    @Test("content directly under a wrapper is line-cut rather than shipped past the budget")
    func hugeWrapperDirectContentIsLineCutNotShippedWhole() throws {
        // Given
        let ledger = Array(repeating: "- entry with several words in it", count: 30)
            .joined(separator: "\n")
        let wrapped = "# History\n" + ledger + "\n## 2026-07-01\ntail one\n## 2026-07-02\ntail two\n"
        
        // When
        let (_, cut) = try open(wrapped, budget: 30)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.truncatedWithin == "# History")
        #expect(cut.shownWords <= 30)
        #expect(cut.omitted.map { section in section.path } ==
            ["# History > ## 2026-07-01", "# History > ## 2026-07-02"])
        #expect(!cut.shown.contains("tail one"))
    }
    
    @Test("a body with no headings has no boundary to cut on, so it is cut by line")
    func headingFreeBodyIsLineCutUnderBudget() throws {
        // Given
        
        // When
        let (_, cut) = try open("three words here\nand five more words now\n", budget: 3)
        
        // Then
        #expect(cut.truncated)
        #expect(cut.truncatedWithin == "(preamble)")
        #expect(cut.shown == "three words here")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func open(_ content: String, budget: Int) throws -> (note: NoteView, cut: BudgetCut) {
        #expect(home.createNote(id: "harbor", content: content).status == "ok")
        
        let (note, _, cut) = try home.readScope { db in
            try home.notesService.getBudget(db, id: "harbor", budget: budget, sessionId: nil)
        }
        
        return (note, cut)
    }
}
