//
//  RequestJournalTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
import SQLiteKit
import Testing
@testable import LLMemory

@Suite("Request Journal Tests", .serialized)
struct RequestJournalTests {
    enum Command: CaseIterable {
        case read
        case write
        case bootstrap
    }
    
    /// Finds nothing, and lets nothing more be written to a folder once it was asked.
    private struct ClosingRule: CorpusDBLintRule {
        // MARK: - Property
        let code = "tag-near-duplicate"
        let severity = LintSeverity.warn
        let folder: String
        
        // MARK: - Initializer
        // MARK: - Public
        func check(_ db: StoreTransaction, _ tuning: LintTuning) throws -> [LintFinding] {
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
            
            return []
        }
        
        // MARK: - Private
    }
    
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a request whose process ended before its commit leaves the files as they were")
    func cutShortRequestIsTakenBack() async throws {
        // Given
        home.createNote(id: "garden.changed")
        home.createNote(id: "garden.deleted")
        home.createNote(id: "garden.linked")
        
        let changed = home.layout.file(forId: "garden.changed")
        let linked = home.layout.file(forId: "garden.linked")
        let outside = home.url.appendingPathComponent("outside.md")
        
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600, .modificationDate: Date(timeIntervalSince1970: 1_700_000_000)],
            ofItemAtPath: changed.path
        )
        try FileManager.default.moveItem(at: linked, to: outside)
        try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: outside)
        
        let before = try files(of: home.url)
        
        // When
        let left = try await diskDuring(###"""
            [{"op":"patch_section","id":"garden.changed","section":"## A","action":"append","content":"more"},
             {"op":"delete_note","id":"garden.deleted","reason":"r"},
             {"op":"set_frontmatter","id":"garden.linked","fields":{"title":"x"}},
             {"op":"create_note","id":"garden.made","title":"t","summary":"s","tags":["t"],"content":"x"}]
            """###)
        defer { try? FileManager.default.removeItem(at: left) }
        
        #expect(try files(of: left) != before)
        
        let session = try await Session.open(home: left.path)
        let known = try await session.store.run(FetchNoteIdsOperation())
        
        // Then
        #expect(try files(of: left) == before)
        #expect(Set(known) == ["garden.changed", "garden.deleted", "garden.linked"])
        #expect(!session.context.layout.journal.isPresent)
    }
    
    @Test("whichever command comes next, it finds the files of a request that was cut short put back", arguments: Command.allCases)
    func nextCommandPutsBack(command: Command) async throws {
        // Given
        home.createNote(id: "garden.changed")
        
        let file = home.layout.file(forId: "garden.changed")
        let before = try files(of: home.url)
        
        try writeHalf(over: "garden.changed")
        
        // When
        let text = switch command {
        case .read: try await home.store.read { _ in try String(contentsOf: file, encoding: .utf8) }
        case .write: try await home.store.write { _ in try String(contentsOf: file, encoding: .utf8) }
        case .bootstrap: try await indexedTitle()
        }
        
        // Then
        #expect(!text.contains("half"))
        #expect(try files(of: home.url) == before)
    }
    
    @Test("a request that was committed is kept, though its journal is still there")
    func committedRequestIsKept() async throws {
        // Given
        home.createNote(id: "garden.changed")
        
        let left = try await diskDuring(
            ##"[{"op":"set_frontmatter","id":"garden.changed","fields":{"title":"x"}}]"##,
            failing: false
        )
        defer { try? FileManager.default.removeItem(at: left) }
        
        #expect(!home.layout.journal.isPresent)
        
        // When
        try FileManager.default.copyItem(at: journalFile(in: left), to: journalFile(in: home.url))
        try await home.store.read { _ in }
        
        // Then
        #expect(try home.bodyText(of: "garden.changed").contains("title: x"))
        #expect(!home.layout.journal.isPresent)
    }
    
    @Test("a request whose commit fails leaves the files as they were")
    func failedCommitIsTakenBack() async throws {
        // Given
        home.createNote(id: "garden.changed")
        let before = try files(of: home.url)
        
        // When
        let left = try await diskDuring(##"[{"op":"set_frontmatter","id":"garden.changed","fields":{"title":"x"}}]"##)
        defer { try? FileManager.default.removeItem(at: left) }
        
        // Then
        #expect(try files(of: home.url) == before)
        #expect(!home.layout.journal.isPresent)
    }
    
    @Test("a line that was cut short is of a file that nothing was written to")
    func lineCutShortIsLeft() throws {
        // Given
        let whole = try home.writeNoteFile(id: "garden.whole", body: "as it was")
        let cut = try home.writeNoteFile(id: "garden.cut", body: "as it was")
        let journal = home.layout.journal
        
        _ = try journal.begin()
        try journal.record(FileSnapshot(of: whole), at: "cortex/garden/whole.md")
        try journal.record(FileSnapshot(of: cut), at: "cortex/garden/cut.md")
        try Data("half".utf8).write(to: whole)
        try Data("by hand".utf8).write(to: cut)
        
        let file = journalFile(in: home.url)
        try Data(contentsOf: file).dropLast(9).write(to: file)
        
        // When
        try journal.settle(kept: nil)
        
        // Then
        #expect(try String(contentsOf: whole, encoding: .utf8).contains("as it was"))
        #expect(try String(contentsOf: cut, encoding: .utf8) == "by hand")
    }
    
    @Test("while a file cannot be put back every command is refused with its path, and it is put back once it can be")
    func refusedUntilPutBack() async throws {
        // Given
        home.createNote(id: "garden.changed")
        
        let before = try files(of: home.url)
        let folder = home.layout.file(forId: "garden.changed").deletingLastPathComponent().path
        
        try writeHalf(over: "garden.changed")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // When
        let refusals = [await refusal(), await refusal()]
        
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        try await home.store.read { _ in }
        
        // Then
        #expect(refusals.allSatisfy { refusal in refusal.contains("cortex/garden/changed.md") }, "\(refusals)")
        #expect(try files(of: home.url) == before)
    }
    
    @Test("a request that fails is answered with what could not be put back, and holds up no command after it")
    func toldFailureHoldsUpNothing() async throws {
        // Given
        home.createNote(id: "garden.changed")
        
        let file = home.layout.file(forId: "garden.changed")
        let folder = file.deletingLastPathComponent().path
        let engine = OperationsEngine(
            lintRules: LintRuleRegistry(corpusDBRules: [ClosingRule(folder: folder)]),
            keywords: FrequencyKeywordExtractor(),
            brain: home.brain
        )
        
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // When
        let result = try await home.store.write { db in
            engine.apply(db, ["ops": [
                ["op": "set_frontmatter", "id": "garden.changed", "fields": ["title": "x"]],
                ["op": "dismiss_candidate", "target": "any", "kind": "lint:tag-near-duplicate", "reason": "r"]
            ]])
        }
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.recoveryFailed == [file.path])
        #expect(await refusal() == "none")
    }
    
    @Test("a file that the request had not written yet is not among what could not be put back")
    func unwrittenFileNeedsNoPuttingBack() async throws {
        // Given
        home.createNote(id: "garden.changed")
        
        let engine = home.operationsEngine
        let folder = home.layout.file(forId: "garden.changed").deletingLastPathComponent().path
        
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        
        // When
        let result = try await home.store.write { db in
            engine.apply(db, ["ops": [["op": "set_frontmatter", "id": "garden.changed", "fields": ["title": "x"]]]])
        }
        
        // Then
        #expect(result.status == "failed")
        #expect(result.recoveryFailed.isEmpty)
    }
    
    // MARK: - Private
    private func refusal() async -> String {
        do {
            try await home.store.read { _ in }
            
            return "none"
        } catch {
            return "\(error)"
        }
    }
    
    /// The brain as it is on disk after every file of a request was written and before its commit, which is what is left
    /// when the process ends there. The commit then fails, unless it is told not to.
    private func diskDuring(_ operations: String, failing: Bool = true) async throws -> URL {
        let left = FileManager.default.temporaryDirectory.appendingPathComponent("llmemory-test-\(UUID().uuidString)")
        let payload = #"{"ops":\#(operations),"rationale":"test"}"#
        let engine = home.operationsEngine
        let url = home.url
        
        do {
            try await home.store.write { db in
                let result = engine.apply(db, engine.decodePayload(payload) ?? [:])
                
                guard result.status == "ok" else { throw TestFailure(result.error) }
                
                try FileManager.default.copyItem(at: url, to: left)
                // The process that held it is gone, and SQLite makes it again.
                try? FileManager.default.removeItem(at: left.appendingPathComponent("data/memory.db-shm"))
                
                if failing { throw CancellationError() }
            }
        } catch is CancellationError { }
        
        return left
    }
    
    private func writeHalf(over id: String) throws {
        let file = home.layout.file(forId: id)
        let journal = home.layout.journal
        
        _ = try journal.begin()
        try journal.record(FileSnapshot(of: file), at: home.layout.requireRelative(of: file))
        try "---\ntitle: half\n---\n\nhalf\n".write(to: file, atomically: true, encoding: .utf8)
    }
    
    /// What the brain takes the note for once it was brought up to this build, which reads its files.
    private func indexedTitle() async throws -> String {
        try await Bootstrapper(session: home.session).bootstrap()
        
        return try home.read { database in
            try String.fetchOne(database, sql: "SELECT title FROM notes") ?? "none"
        }
    }
    
    private func journalFile(in brain: URL) -> URL {
        brain.appendingPathComponent("data/request.journal")
    }
    
    /// Each file and link of the cortex with what it holds, its permissions and its time.
    private func files(of brain: URL) throws -> [String: String] {
        let fileManager = FileManager.default
        let cortex = brain.appendingPathComponent("cortex").path
        
        return try fileManager.subpathsOfDirectory(atPath: cortex).reduce(into: [:]) { files, path in
            let full = cortex + "/" + path
            let attributes = try fileManager.attributesOfItem(atPath: full)
            
            switch attributes[.type] as? FileAttributeType {
            case .typeDirectory?:
                break
                
            case .typeSymbolicLink?:
                files[path] = try "to " + fileManager.destinationOfSymbolicLink(atPath: full)
                
            default:
                let modifiedAt = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
                
                files[path] = "\(attributes[.posixPermissions] ?? 0) \(Int(modifiedAt)) \(try String(contentsOfFile: full, encoding: .utf8))"
            }
        }
    }
}
