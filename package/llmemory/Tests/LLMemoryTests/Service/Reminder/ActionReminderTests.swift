//
//  ActionReminderTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

/// What LLMEMORY-4 asks of an implementation that its cases have no form for.
@Suite("Action Reminder Tests", .serialized)
struct ActionReminderTests {
    // MARK: - Property
    private static let payload = #"{"ops":[{"op":"flag","id":"other","kind":"reconsolidate","reason":"r"}],"rationale":"t"}"#
    
    private let home: MemoryHome
    private let session = SessionId("x")
    
    private var sut: any OperationsServiceable { home.container.operations }
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "rule", title: "Rule", summary: "how to flag", fields: ["governs": ["flag"]])
        home.createNote(id: "other")
    }
    
    // MARK: - Test
    @Test("applying gives the note, and what it says in a line, beside what it did")
    func applyGives() async {
        // Given
        
        // When
        let result = await sut.apply(payloadJSON: Self.payload, sessionId: session)
        
        // Then
        #expect(result.status == "ok")
        #expect(result.governedBy.map { note in [note.id, note.title, note.summary] } == [["rule", "Rule", "how to flag"]])
    }
    
    @Test("a dry run gives the note, and then the session has it for the others")
    func dryRunGives() async throws {
        // Given
        
        // When
        let dryRun = await sut.dryRun(payloadJSON: Self.payload, sessionId: session)
        let applied = await sut.apply(payloadJSON: Self.payload, sessionId: session)
        let described = try await sut.remind(of: ["flag"], sessionId: session)
        let elsewhere = await sut.apply(payloadJSON: Self.payload, sessionId: SessionId("y"))
        
        // Then
        #expect(dryRun.status == "ok")
        #expect(dryRun.governedBy.map(\.id) == ["rule"])
        #expect(applied.governedBy.isEmpty)
        #expect(described.isEmpty)
        #expect(elsewhere.governedBy.map(\.id) == ["rule"])
    }
    
    @Test("looking into an operation gives the note, and then the session has it for the others")
    func descriptionGives() async throws {
        // Given
        
        // When
        let described = try await sut.remind(of: ["flag"], sessionId: session)
        let dryRun = await sut.dryRun(payloadJSON: Self.payload, sessionId: session)
        
        // Then
        #expect(described.map(\.id) == ["rule"])
        #expect(dryRun.governedBy.isEmpty)
    }
    
    @Test("upkeep removes a reminder once no brain could still hold a note back for it")
    func upkeepRemovesPastReminders() throws {
        // Given
        try home.write { database in
            for (label, age) in [("past", 7_201), ("held", 7_100)] {
                try RecordRemindersOperation(noteIds: ["rule"], label: label, now: home.now - age).execute(database)
            }
        }
        
        // When
        let result = try home.write { database in try home.consolidateService.integrate(StoreTransaction(database)) }
        
        // Then
        let left = try home.read { database in try String.fetchAll(database, sql: "SELECT label FROM reminders") }
        
        #expect(result.summary.remindersPruned == 1)
        #expect(left == ["held"])
    }
    
    @Test("a request that carries no label is given the note each time and leaves no reminder")
    func unlabeledRequestLeavesNoReminder() async throws {
        // Given
        
        // When
        let given = [
            try await sut.remind(of: ["flag"], sessionId: nil),
            await sut.apply(payloadJSON: Self.payload, sessionId: nil).governedBy
        ]
        
        // Then
        let count = try home.read { database in try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM reminders") }
        
        #expect(given.map { notes in notes.map(\.id) } == [["rule"], ["rule"]])
        #expect(count == 0)
    }
    
    @Test("a dry run that is rejected gives the note too")
    func rejectedDryRunGives() async {
        // Given
        
        // When
        let result = await sut.dryRun(payloadJSON: #"{"ops":[{"op":"flag"}]}"#, sessionId: session)
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.governedBy.map(\.id) == ["rule"])
    }
    
    @Test("a request with no operations takes no action", arguments: ["[]", "{}", #"{"ops":[]}"#])
    func nothingAskedGivesNothing(payload: String) async {
        // Given
        
        // When
        let applied = await sut.apply(payloadJSON: payload, sessionId: session)
        let dryRun = await sut.dryRun(payloadJSON: payload, sessionId: session)
        
        // Then
        #expect(applied.status == "rejected")
        #expect(applied.governedBy.isEmpty)
        #expect(dryRun.governedBy.isEmpty)
    }
    
    @Test("what was done and then undone does not count")
    func undoneDoesNotCount() {
        // Given
        
        // When
        let result = home.apply([
            ["op": "set_frontmatter", "id": "other", "fields": ["governs": ["patch_section"]]],
            ["op": "patch_section", "id": "other", "section": "## A", "action": "append", "content": "## A\nagain"]
        ])
        
        // Then
        #expect(result.status == "rejected", "it has to fail after the first operation was carried out")
        #expect(result.governedBy.isEmpty)
    }
    
    @Test("a file whose list is of another form names no action, and the line is a fault", arguments: ["[flag] x", "[\"flag\"]", "[2]"])
    func fileWithAnotherForm(list: String) throws {
        // Given
        let file = try home.indexedPath(of: "rule")
        let text = try String(contentsOf: file, encoding: .utf8)
        try text.replacingOccurrences(of: "governs: [flag]", with: "governs: \(list)")
            .write(to: file, atomically: true, encoding: .utf8)
        
        // When
        let result = try Indexer().buildLocked(home.connection(), home.brain, rebuild: false)
        
        // Then
        #expect(result.faults.map(\.path) == ["cortex/rule.md"])
        #expect(home.apply(["op": "flag"]).governedBy.isEmpty)
    }
    
    @Test("an operation that gives anything but a list of texts is refused", arguments: [#""flag""#, "[1]", "null", "{}"])
    func operationWithAnotherForm(value: String) async {
        // Given
        
        // When
        let set = await sut.apply(
            payloadJSON: #"{"ops":[{"op":"set_frontmatter","id":"rule","fields":{"governs":\#(value)}}]}"#,
            sessionId: nil
        )
        let created = await sut.apply(
            payloadJSON: #"{"ops":[{"op":"create_note","id":"new","title":"t","summary":"s","tags":["flow"],"content":"x","governs":\#(value)}]}"#,
            sessionId: nil
        )
        
        // Then
        #expect(set.status == "rejected")
        #expect(created.status == "rejected")
        #expect(home.apply(["op": "flag"]).governedBy.map(\.id) == ["rule"])
    }
    
    @Test("what notes name is projected from the files alone")
    func rebuildReproduces() throws {
        // Given
        try home.write { database in try database.execute(sql: "DELETE FROM note_actions") }
        
        #expect(try home.verify(level: .l2).msgs.contains { message in message.contains("action-mismatch\trule") })
        
        // When
        _ = try Indexer().buildLocked(home.connection(), home.brain, rebuild: true)
        
        // Then
        #expect(home.apply(["op": "flag"]).governedBy.map(\.id) == ["rule"])
        #expect(try home.verify(level: .l2).ok)
    }
    
    // MARK: - Public
    // MARK: - Private
}
