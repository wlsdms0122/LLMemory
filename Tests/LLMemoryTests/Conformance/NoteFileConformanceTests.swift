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
        try replay.run(sut) { expectation, database, now in
            if expectation.known == true {
                #expect(try FetchNoteIdsOperation().execute(database).sorted() == expectation.notes)
            } else if let id = expectation.note {
                try check(try known(id, database), says: expectation, inOrder: false)
            } else if let pair = expectation.pair {
                let weight = try LinkReader(plasticity: home.plasticity)
                    .pairs(database, touching: [pair[0]], at: now)
                    .first { weight in weight.other(than: pair[0]) == pair[1] }?
                    .weight ?? 0
                
                #expect(abs(weight - (try #require(expectation.weight))) < 1e-9)
            } else if let action = expectation.governs {
                #expect(try home.notesService.list(database, .init(actions: [action])).map(\.id) == expectation.governing)
            } else if let text = expectation.text {
                let found = try NoteSearcher(keywords: FrequencyKeywordExtractor(), tuning: home.retrievalTuning)
                    .search(database, query: text, limit: 10)
                
                #expect(found.map(\.id) == expectation.matches)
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
                #expect(try bytes(fields[key]?.strings?.sorted()) == bytes(names.sorted()), "\(key)")
            } else {
                #expect(try bytes(fields[key]) == bytes(value), "\(key)")
            }
        }
    }
    
    /// Two strings of one canonical form are equal to Swift, and are not one text.
    private func bytes(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        
        return try encoder.encode(value)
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
