//
//  SectionRowsTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("SectionRows Tests")
struct SectionRowsTests {
    // MARK: - Property
    private let sectionEdit = SectionEdit()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("lines that end with a carriage return and a line feed are parted the same way")
    func carriageReturnsPartLines() {
        // Given
        
        // When
        let (preamble, rows) = sectionEdit.sectionRows("intro\r\n## A\r\na-body\r\n## B\r\nb-body\r\n")
        
        // Then
        #expect(preamble == "intro")
        #expect(rows.map(\.path) == ["## A", "## B"])
        #expect(rows[0].text.contains("a-body"))
    }
    
    @Test("text before the first heading is preamble, and each section owns only its own lines")
    func preambleAndDirectContentSplit() {
        // Given
        let body = """
        intro line

        ## A
        a-body
        ### A1
        a1-body
        ## B
        b-body
        """
        
        // When
        let (preamble, rows) = sectionEdit.sectionRows(body)
        
        // Then
        #expect(preamble == "intro line\n")
        #expect(rows.map { row in row.path } == ["## A", "## A > ### A1", "## B"])
        #expect(rows[0].text.contains("a-body"))
        #expect(!rows[0].text.contains("a1-body"))
        #expect(rows[1].text.contains("a1-body"))
        #expect(rows[2].text.contains("b-body"))
    }
    
    @Test("every line lands in exactly one row: the decomposition loses nothing")
    func everyLineLandsInExactlyOneRow() {
        // Given
        let body = "pre\n## A\nx\n### B\ny\n#### C\nz\n## D\nw\n"
        
        // When
        let (preamble, rows) = sectionEdit.sectionRows(body)
        let reassembled = ([preamble] + rows.map { row in row.text })
            .filter { text in !text.isEmpty }
            .joined(separator: "\n") + "\n"
        
        // Then
        #expect(reassembled == body)
    }
    
    @Test("a body with no heading is all preamble and no rows")
    func headingFreeBodyIsAllPreamble() {
        // Given
        
        // When
        let (preamble, rows) = sectionEdit.sectionRows("just text\nno headings\n")
        
        // Then
        #expect(preamble == "just text\nno headings")
        #expect(rows.isEmpty)
    }
    
    @Test("a heading inside a fence stays inside the section that owns the fence")
    func fencedHeadingsStayInOwnerSection() {
        // Given
        let body = "## A\n```\n## not-a-heading\n```\n## B\nb\n"
        
        // When
        let (_, rows) = sectionEdit.sectionRows(body)
        
        // Then
        #expect(rows.map { row in row.path } == ["## A", "## B"])
        #expect(rows[0].text.contains("## not-a-heading"))
    }
    
    // MARK: - Public
    // MARK: - Private
}
