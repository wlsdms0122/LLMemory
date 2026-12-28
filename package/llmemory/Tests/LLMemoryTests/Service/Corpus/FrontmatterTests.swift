//
//  FrontmatterTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Frontmatter Tests")
struct FrontmatterTests {
    // MARK: - Property
    private let sut = Frontmatter()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a fault says what the line should have been", arguments: [
        ("tags: a, b", "line 2: 'tags' must be a list in brackets, such as [a, b]"),
        ("governs: [create-note]", "line 2: 'governs' must be a list of action names in brackets, such as [create_note, commit]"),
        ("source: [/a]", "line 2: 'source' must be one source, or a JSON array of texts such as [\"/a/b.swift\"]"),
        ("priority: high", "line 2: 'priority' must be eager or lazy"),
        ("stale: yes", "line 2: 'stale' must be true or false"),
        ("template: A b", "line 2: 'template' must be a note id"),
        ("trashed_at: now", "line 2: 'trashed_at' must be a whole number of seconds since 1970"),
        ("id: a", "line 2: 'id' is not a field, since the note's id is where its file is"),
        ("- a", "line 2: not a 'key: value' field"),
        ("title: a\ntitle: b", "line 2: 'title' is given again further down, and the last one counts")
    ])
    func faultIsTold(line: String, message: String) {
        // Given
        
        // When
        let reading = sut.read(Data("---\n\(line)\n---\n".utf8))
        
        // Then
        #expect(reading.faults.map(\.description) == [message])
    }
    
    @Test("a file with a fault is not given to one who will write it again")
    func faultIsThrownToAWriter() {
        // Given
        
        // When
        
        // Then
        #expect(throws: FrontmatterFault(line: 2, reason: .noField)) { try sut.parse("---\nx\n---\n") }
    }
    
    @Test("a file is written with its fields in one order, and only those it has")
    func layout() throws {
        // Given
        var document = FrontmatterDocument(title: "t", priority: "eager", summary: "s", tags: ["a", "b"])
        document.entities = ["e"]
        document.governs = ["commit"]
        document.source = ["/a/b.swift", "a \"note\""]
        document.template = "t.u"
        document.stale = true
        document.invalidatedAt = 5
        document.invalidatedReason = "r"
        document.extra = ["b": "2", "a": "1"]
        
        // When
        
        // Then
        #expect(try sut.dump(document) == """
            ---
            title: t
            priority: eager
            tags: [a, b]
            summary: s
            entities: [e]
            governs: [commit]
            source: ["/a/b.swift","a \\"note\\""]
            template: t.u
            stale: true
            invalidated_at: 5
            invalidated_reason: r
            a: 1
            b: 2
            ---
            
            
            """)
        #expect(sut.read(Data(try sut.dump(document).utf8)).document == document)
    }
    
    @Test("a value that no line could hold is not written")
    func unwritable() {
        // Given
        let documents = [
            FrontmatterDocument(title: "a\nb"),
            FrontmatterDocument(summary: "a\rb"),
            FrontmatterDocument(priority: "high"),
            FrontmatterDocument(tags: ["a,b"]),
            FrontmatterDocument(tags: [" "]),
            FrontmatterDocument(extra: ["own": "a\nlocked: true"])
        ]
        
        // When
        
        // Then
        for document in documents {
            #expect(throws: FrontmatterError.self) { try sut.dump(document) }
        }
    }
    
    @Test("a file is written with one empty line before its text, however many it had", arguments: [0, 1, 3])
    func emptyLinesBeforeTheText(count: Int) throws {
        // Given
        let fields = "---\ntitle: t\npriority: lazy\ntags: [lamp]\nsummary: s\n---\n"
        let text = "# Heading\n\nline\n"
        
        // When
        let (document, body) = try sut.parse(fields + String(repeating: "\n", count: count) + text)
        
        // Then
        #expect(try sut.dump(document) + body == fields + "\n" + text)
    }
    
    @Test("a note without sources is written without the field", arguments: ["", "source: []\n"])
    func noSource(line: String) throws {
        // Given
        
        // When
        let (document, _) = try sut.parse("---\ntitle: t\n\(line)---\n\nbody\n")
        
        // Then
        #expect(document.source.isEmpty)
        #expect(try !sut.dump(document).contains("source:"))
    }
    
    // MARK: - Public
    // MARK: - Private
}
