//
//  BrainHome.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLite
@testable import LLMemory

// A state root a test can write notes into. Ops always land in whichever home is currently bound, so
// this is deliberately a contract about location rather than about a connection.
protocol BrainHome {
    var url: URL { get }
    // One clock reading per home, so everything a test writes shares a timestamp.
    var now: Int { get }
    var session: Session { get }
}

extension BrainHome {
    // MARK: - Public
    var path: String { url.path }

    // The store the services take, and the driver underneath it for the
    // probes that want a connection rather than a transaction.
    var store: BrainStore { session.store }

    var storage: SQLiteStorage { session.store.driver }

    // What the services take alongside the store — this home's brain.
    var brain: BrainContext { session.context }

    func database() throws -> Connection {
        try storage.connect()
    }

    // What the lifecycle scopes take, where a test drives one of them directly.
    func connection() throws -> StoreConnection {
        StoreConnection(try database())
    }

    func read<T>(_ body: (Database) throws -> T) throws -> T {
        try database().read(body)
    }

    // The production shape — a read scope handed in, never hand-assembled
    // at the call site. Raw `read` stays for SQL probes.
    func readScope<T>(_ body: (StoreTransaction) throws -> T) throws -> T {
        try connection().read(body)
    }

    func verify(level: IntegrityLevel) throws -> (ok: Bool, msgs: [String]) {
        try readScope { db in try IndexVerifier().verify(db, brain, level: level) }
    }

    // No fence around it: a fixture owns its own temporary brain, so there is
    // nothing to be exclusive against. The fence a production write takes is
    // `BrainStore.exclusive`, and the suites that drive it go through the store.
    //
    // The caches are reloaded on the way out, which is what the store's
    // announcement does for a production write. Without it a fixture that
    // wrote a config or gene row would go on reading the value the process
    // warmed with.
    func write<T>(_ body: (Database) throws -> T) throws -> T {
        try database().write { database in
            let result = try body(database)

            try brain.loadCommitted(StoreTransaction(database))

            return result
        }
    }

    var container: Container { Container(storage: store, brain: brain, recordsUse: true) }

    // Concrete services, for the tests that drive a scope-taking core
    // directly. The container hands out contracts, and those contracts carry
    // only what a production collaborator calls — so a test that wants the
    // sync core inside an open scope assembles the implementation itself
    // rather than widening the contract until the test fits through it.
    var retrievalService: RetrievalService { RetrievalService(storage: store, brain: brain, keywords: FrequencyKeywordExtractor(), entities: PatternEntityHinter()) }

    var lintScanner: LintScanner { LintScanner(rules: LintRuleRegistry(), brain: brain) }

    var candidateDetector: CandidateDetector { CandidateDetector(brain: brain, keywords: FrequencyKeywordExtractor()) }
    var neighborFinder: NeighborFinder { NeighborFinder(keywords: FrequencyKeywordExtractor(), tuning: retrievalTuning, layout: brain.layout) }

    // The tuning an operation would otherwise have read off the brain — the
    // production values, so a test that does not care about a threshold gets
    // the same one the service would have passed.
    var retrievalTuning: RetrievalTuning { RetrievalTuning(brain.genes) }

    var plasticity: LinkPlasticity { LinkPlasticity(brain.genes) }

    var activationTuning: ActivationTuning { ActivationTuning(brain) }

    var lintTuning: LintTuning { LintTuning(brain) }

    var lintService: LintService { LintService(storage: store, brain: brain, scanner: lintScanner) }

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
            // One tag by default so fixtures read the way the corpus does — nothing
            // requires it, so a test that cares passes its own tags.
            "tags": tags ?? ["flow"],
            "content": content
        ]

        for (key, value) in fields { operation[key] = value }

        return apply(operation)
    }

    func indexedPath(of id: String) throws -> URL {
        let known = try read { database in
            try Int.fetchOne(database, sql: "SELECT 1 FROM notes WHERE id = ?", arguments: [id])
        }

        guard known != nil else { throw TestFailure("no indexed path for \(id)") }

        return url.appendingPathComponent(session.context.layout.relativeFile(forId: id))
    }

    func bodyText(of id: String) throws -> String {
        try String(contentsOf: try indexedPath(of: id), encoding: .utf8)
    }

    // Replaces a note's body on disk, keeping its frontmatter and going around the ops layer. Some
    // states — a duplicate heading, say — are exactly what ops refuses to create, and a test about
    // living with such a note has to be able to produce one.
    func overwriteBody(of id: String, with body: String) throws {
        let file = try indexedPath(of: id)
        let (fields, _) = try Frontmatter().parse(try String(contentsOf: file, encoding: .utf8))

        try (Frontmatter().dump(fields) + body).write(to: file, atomically: true, encoding: .utf8)
    }

    // Writes a whole note file directly, then leaves indexing to the caller. Reference markers and
    // entity rows are derived at index time, so a test about them needs the file to exist first.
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

    // Inserts catalog rows with no file behind them, for tests whose subject is the graph or the
    // ranking over it — there a note only needs to exist as a row.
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
