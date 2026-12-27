//
//  EagerCapInvariantTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("EagerCapInvariant Tests", .serialized)
struct EagerCapInvariantTests {
    // MARK: - Property
    private let home: MemoryHome
    private let cap: Int
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        cap = home.config.getInt("eager.max_count", default: 20)
    }
    
    // MARK: - Test
    @Test("a request that would pass the cap leaves nothing behind")
    func createsPastTheCapAreRefused() throws {
        // Given
        
        // When
        let result = home.apply(notes(cap + 1, priority: "eager"))
        
        // Then
        #expect(result.status == "failed")
        #expect(result.error.contains("eager cap"), "\(result.error)")
        #expect(try !home.noteExists("lamp-0"))
    }
    
    @Test("a note is not made eager past the cap")
    func promotionPastTheCapIsRefused() throws {
        // Given
        #expect(home.apply(notes(cap, priority: "eager")).status == "ok")
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(["op": "set_frontmatter", "id": "harbor", "fields": ["priority": "eager"]])
        
        // Then
        #expect(result.status == "failed")
        #expect(try home.bodyText(of: "harbor").contains("priority: lazy"))
    }
    
    @Test("a brain already over the cap still takes a lazy note, and an eager one can be made lazy")
    func brainOverTheCapStaysWritable() throws {
        // Given
        #expect(home.apply(notes(cap + 2, priority: "lazy")).status == "ok")
        
        try home.write { database in try database.execute(sql: "UPDATE notes SET priority = 'eager'") }
        
        // When
        let created = home.createNote(id: "harbor")
        let demoted = home.apply(["op": "set_frontmatter", "id": "lamp-0", "fields": ["priority": "lazy"]])
        
        // Then
        #expect(created.status == "ok", "\(created.error)")
        #expect(demoted.status == "ok", "\(demoted.error)")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func notes(_ count: Int, priority: String) -> [[String: Any]] {
        (0 ..< count).map { index in
            [
                "op": "create_note", "id": "lamp-\(index)", "title": "title", "tags": ["flow"],
                "summary": "summary", "content": "body\n", "priority": priority
            ]
        }
    }
}
