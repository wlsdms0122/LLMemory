//
//  BrainStoreTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("BrainStore Tests", .serialized)
struct BrainStoreTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a reading of notes finds the rows and the files of one state, whatever another process writes meanwhile")
    func readingHoldsOffRequests() async throws {
        // Given
        home.createNote(id: "garden.rose", title: "before")
        
        let file = home.layout.file(forId: "garden.rose")
        let other = try await Brain.open(home: home.url.path)
        let looked = Gate()
        
        // When
        let request = Task.detached {
            await looked.wait()
            
            return await other.operations.apply(
                payloadJSON: #"{"ops":[{"op":"set_frontmatter","id":"garden.rose","fields":{"title":"after"}}],"rationale":"r"}"#
            )
        }
        let (row, text) = try await home.store.readNotes { db in
            let row = try FetchNoteHeaderOperation(noteId: "garden.rose").execute(db)?.title
            
            looked.open()
            // Long enough for the request to be done, were it let in.
            Thread.sleep(forTimeInterval: 0.3)
            
            return (row, try String(contentsOf: file, encoding: .utf8))
        }
        let result = await request.value
        
        // Then
        #expect(row == "before")
        #expect(text.contains("title: before"), "\(text)")
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.bodyText(of: "garden.rose").contains("title: after"))
    }
    
    // MARK: - Public
    // MARK: - Private
}
