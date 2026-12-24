//
//  BrainHome.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLite
@testable import LLMemory

protocol BrainHome {
    var url: URL { get }
    // One clock reading per home, so everything a test writes shares a timestamp.
    var now: Int { get }
    var session: Session { get }
}

extension BrainHome {
    // MARK: - Public
    var store: BrainStore { session.store }

    var storage: SQLiteStorage { session.store.driver }

    var brain: BrainContext { session.context }

    func database() throws -> Connection {
        try storage.connect()
    }

    func connection() throws -> StoreConnection {
        StoreConnection(try database())
    }

    func read<T>(_ body: (Database) throws -> T) throws -> T {
        try database().read(body)
    }

    func readScope<T>(_ body: (StoreTransaction) throws -> T) throws -> T {
        try connection().read(body)
    }

    func verify(level: IntegrityLevel) throws -> (ok: Bool, msgs: [String]) {
        try readScope { db in try IndexVerifier().verify(db, brain, level: level) }
    }

    /// The caches are read again on the way out, as the store has them read after a write of its own.
    func write<T>(_ body: (Database) throws -> T) throws -> T {
        try database().write { database in
            let result = try body(database)

            try brain.loadCommitted(StoreTransaction(database))

            return result
        }
    }

    var container: Container { Container(storage: store, brain: brain, recordsUse: true) }

    // The container gives contracts, which do not have what runs inside an open scope.
    var retrievalService: RetrievalService { RetrievalService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor(), entities: PatternEntityHinter()) }

    var lintScanner: LintScanner { LintScanner(rules: LintRuleRegistry(), brain: brain) }

    var candidateDetector: CandidateDetector { CandidateDetector(brain: brain, keywords: FrequencyKeywordExtractor()) }
    var neighborFinder: NeighborFinder { NeighborFinder(keywords: FrequencyKeywordExtractor(), tuning: retrievalTuning, layout: brain.layout) }

    var retrievalTuning: RetrievalTuning { RetrievalTuning(brain.genes) }

    var plasticity: LinkPlasticity { LinkPlasticity(brain.genes) }

    var activationTuning: ActivationTuning { ActivationTuning(brain) }

    var lintTuning: LintTuning { LintTuning(brain) }

    var genomeService: GenomeService {
        GenomeService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor(), entities: PatternEntityHinter())
    }

    var notesService: NotesService {
        NotesService(storage: store, brain: brain, retrieval: retrievalService)
    }

    var consolidateService: ConsolidateService {
        ConsolidateService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor())
    }

    var operationsEngine: OperationsEngine { OperationsEngine(lint: lintScanner, keywords: FrequencyKeywordExtractor(), brain: brain) }

    @discardableResult
    func apply(_ operations: [[String: Any]]) -> OperationsResult {
        OperationsEngine.apply(storage, brain, ["ops": operations, "rationale": "test"])
    }

    @discardableResult
    func apply(_ operation: [String: Any]) -> OperationsResult {
        apply([operation])
    }

    func dryRun(_ operations: [[String: Any]]) -> OperationsDryRunResult {
        OperationsEngine.dryRun(storage, brain, ["ops": operations, "rationale": "test"])
    }

    /// The operations a test gives as JSON, which an argument of a test can hold.
    func operations(_ json: String) throws -> [[String: Any]] {
        guard let operations = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]] else {
            throw TestFailure("not a list of operations: \(json)")
        }

        return operations
    }

    func noteExists(_ id: String) throws -> Bool {
        try read { database in try NoteExistsOperation(nid: id).execute(database) }
    }

    @discardableResult
    func createNote(
        id: String,
        title: String = "title",
        summary: String = "summary",
        tags: [String]? = nil,
        content: String = "## A\nbody\n",
        fields: [String: Any] = [:]
    ) -> OperationsResult {
        var operation: [String: Any] = [
            "op": "create_note",
            "id": id,
            "title": title,
            "summary": summary,
            "tags": tags ?? ["flow"],
            "content": content
        ]

        for (key, value) in fields { operation[key] = value }

        return apply(operation)
    }

    func indexedPath(of id: String) throws -> URL {
        guard try noteExists(id) else { throw TestFailure("no indexed path for \(id)") }

        return url.appendingPathComponent(session.context.layout.relativeFile(forId: id))
    }

    func bodyText(of id: String) throws -> String {
        try String(contentsOf: try indexedPath(of: id), encoding: .utf8)
    }

    /// Writes a note's text as a user would, past the operations that refuse some of them.
    func overwriteBody(of id: String, with body: String) throws {
        let file = try indexedPath(of: id)
        let (fields, _) = try Frontmatter().parse(try String(contentsOf: file, encoding: .utf8))

        try (Frontmatter().dump(fields) + body).write(to: file, atomically: true, encoding: .utf8)
    }

    /// Writes a note's file and does not index it.
    @discardableResult
    func writeNoteFile(
        id: String,
        body: String,
        entities: [String] = []
    ) throws -> URL {
        let file = url.appendingPathComponent(session.context.layout.relativeFile(forId: id))

        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let entityLine = entities.isEmpty ? "" : "entities: [\(entities.joined(separator: ", "))]\n"

        try """
        ---
        title: title
        priority: lazy
        tags: [flow]
        summary: summary
        \(entityLine)---

        \(body)
        """.write(to: file, atomically: true, encoding: .utf8)

        return file
    }

    /// Makes rows of notes that have no file.
    func seedBareNotes(ids: [String]) throws {
        try write { database in
            for noteId in ids {
                try database.execute(sql: "INSERT INTO note_identities (id) VALUES (?)", arguments: [noteId])
                try database.execute(sql: """
                    INSERT INTO notes (id, title, summary, priority)
                    VALUES (?, ?, '', 'lazy')
                    """, arguments: [noteId, noteId])
            }
        }
    }

    /// A learned link gets the strength that weighs `weight` at `time`. An asserted one has no weight to give.
    func linkNotes(
        _ source: String,
        _ destination: String,
        kind: String,
        weight: Double = 0.9,
        at time: Int? = nil,
        provenance: String? = nil
    ) throws {
        let isLearned = LinkKind(rawValue: kind)?.isLearned ?? false
        
        try write { database in
            try AddLinkOperation(
                LinkRow(
                    src: source,
                    dst: destination,
                    kind: kind,
                    strength: isLearned ? plasticity.strength(ofWeight: weight) : nil,
                    strengthenedAt: isLearned ? time ?? now : nil,
                    createdAt: time ?? now,
                    provenance: provenance
                )
            )
                .execute(database)
        }
    }
    
    /// What a link weighs now, or nil where there is none.
    func linkWeight(_ first: String, _ second: String, kind: LinkKind) throws -> Double? {
        try read { database in
            try LinkReader(plasticity: plasticity)
                .links(StoreTransaction(database), kind: kind, touching: [first], at: now)
                .first { weighed in Set([weighed.link.src, weighed.link.dst]) == [first, second] }?
                .weight
        }
    }

    func reindexFile(at file: URL) throws {
        try write { database in
            _ = try NoteIndexer().reindex(StoreTransaction(database), brain, file: file)
        }
    }

    func reindexNote(id: String) throws {
        try reindexFile(at: try indexedPath(of: id))
    }

    // MARK: - Private
}
