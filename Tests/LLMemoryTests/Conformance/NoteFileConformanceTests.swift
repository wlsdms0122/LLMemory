//
//  NoteFileConformanceTests.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing
@testable import LLMemory

@Suite("LLMEMORY-5 Conformance Tests")
struct NoteFileConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-5")
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("the cases are there to be run")
    func casesAreFound() {
        #expect(!Self.cases.isEmpty)
    }
    
    @Test("knows of each note what the case says its file says", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, database, _ in
            if expectation.known == true {
                #expect(try FetchNoteIdsOperation().execute(database).sorted() == expectation.notes)
            } else if let id = expectation.note {
                try check(try known(id, database), says: expectation, inOrder: false)
            } else if let id = expectation.open {
                let opened = try home.notesService.get(database, ids: [id], sessionId: nil).found.first
                
                #expect((opened == nil) == (expectation.refused == true))
                
                if opened != nil {
                    let reading = try NoteFile().requireNote(at: home.layout.file(forId: id))
                    
                    #expect(opened?.body == reading.body)
                    try check(try fields(of: reading), says: expectation, inOrder: true)
                }
            }
        }
    }
    
    // MARK: - Private
    private func check(
        _ fields: [String: JSONValue],
        says expectation: ConformanceCase.Expectation,
        inOrder: Bool
    ) throws {
        for (key, value) in try #require(expectation.says) {
            if !inOrder, let names = value?.strings {
                #expect(fields[key]?.strings?.sorted() == names.sorted(), "\(key)")
            } else {
                #expect(fields[key] == value, "\(key)")
            }
        }
    }
    
    /// What a file says, without what a note says that has no such field.
    private func fields(of reading: NoteReading) throws -> [String: JSONValue] {
        let encoded = try JSONEncoder().encode(reading.document)
        var fields = try JSONDecoder().decode([String: JSONValue].self, from: encoded)
        fields["text"] = .string(reading.body)
        
        return withoutDefaults(fields)
    }
    
    /// What the index holds of a note.
    private func known(_ id: String, _ db: StoreTransaction) throws -> [String: JSONValue] {
        let projection = try FetchIndexProjectionOperation().execute(db)
        var fields = try FetchKnownFieldsOperation(noteId: id).execute(db)
        
        for (key, value) in projection.extraByNote[id] ?? [:] { fields[key] = .string(value) }
        
        fields["tags"] = JSONValue((projection.tagsByNote[id] ?? []).sorted())
        fields["governs"] = JSONValue((projection.actionsByNote[id] ?? []).sorted())
        
        return withoutDefaults(fields)
    }
    
    private func withoutDefaults(_ fields: [String: JSONValue]) -> [String: JSONValue] {
        fields.filter { key, value in
            ![.string(""), .array([]), .bool(false)].contains(value) && !(key == "priority" && value == .string("lazy"))
                || key == "text"
        }
    }
}
