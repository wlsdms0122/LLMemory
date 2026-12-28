//
//  SetFrontmatterTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("SetFrontmatter Tests", .serialized)
struct SetFrontmatterTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a field that is not of its type is refused", arguments: [
        #"{"summary":["a"]}"#,
        #"{"priority":1}"#
    ])
    func mistypedFieldIsRefused(fields: String) throws {
        // Given
        home.createNote(id: "harbor")
        
        let before = try home.bodyText(of: "harbor")
        
        // When
        let result = home.apply(try home.operations(#"[{"op":"set_frontmatter","id":"harbor","fields":\#(fields)}]"#))
        
        // Then
        #expect(result.status == "rejected")
        #expect(try home.bodyText(of: "harbor") == before)
    }
    
    @Test("the template a note follows is not set as a field")
    func templateIsRefused() {
        // Given
        home.createNote(id: "harbor")
        home.createNote(id: "frame")
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["template": "frame"]])
        
        // Then
        #expect(result.status == "rejected")
    }
    
    // MARK: - Public
    // MARK: - Private
}
