//
//  Indexer.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Index reconciliation mechanics — scanning cortex/, parsing notes and
// reconciling the projection into the database.
public struct Indexer: Sendable {
    public struct BuildResult: Sendable {
        // MARK: - Property
        public let count: Int
        public let changed: Int
        public let orphans: Int
        public let errors: [String]

        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }

    public struct ReindexOutcome: Sendable {
        public enum Result: Sendable {
            case reindexed(noteId: String, relativePath: String)
            case failure(String)
        }

        // MARK: - Property
        public let filePath: String
        public let result: Result

        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }

    struct Scan: Sendable {
        // MARK: - Property
        let pending: [PendingNote]
        let scannedRels: Set<String>
        let errors: [String]

        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }

    struct PendingNote: Sendable {
        // MARK: - Property
        let file: URL
        let rel: String
        let raw: String
        let contentHash: String
        let fields: FrontmatterDocument
        let body: String

        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }

    // MARK: - Property
    private let noteIndexer = NoteIndexer()
    private let frontmatter = Frontmatter()

    private let noteFile = NoteFile()

    // MARK: - Initializer
    // MARK: - Public
    // Caller holds the write lock (run's write marker or an explicit writeLock).
    // Scanning and parsing stay outside the transaction — only the reconcile
    // holds the lock.
    func buildLocked(
        _ connection: StoreConnection,
        _ brain: BrainContext,
        rebuild: Bool = false
    ) throws -> BuildResult {
        let scanned = scanPending(brain)

        return try connection.write { db in
            try reconcile(
                brain,
                db,
                pending: scanned.pending,
                scannedRels: scanned.scannedRels,
                rebuild: rebuild,
                now: Int(Date().timeIntervalSince1970),
                fileErrors: scanned.errors
            )
        }
    }

    // The corpus scan — file I/O and parsing, no connection involved.
    func scanPending(_ brain: BrainContext) -> Scan {
        let files = brain.layout.scanNotes()
        var scannedRels = Set<String>()
        var pending: [PendingNote] = []
        var fileErrors: [String] = []

        for file in files {
            let relativePath: String
            do {
                relativePath = try brain.layout.requireRelative(of: file)
            } catch {
                fileErrors.append("\(file.path): \(error)")
                continue
            }

            if let rejection = brain.layout.addressRejection(of: file) {
                fileErrors.append("\(relativePath): \(rejection)")
                continue
            }

            scannedRels.insert(relativePath)

            do {
                let text = try String(contentsOf: file, encoding: .utf8)
                let (fields, body) = try frontmatter.parse(text)

                pending.append(
                    PendingNote(
                        file: file,
                        rel: relativePath,
                        raw: text,
                        contentHash: noteFile.contentHash(text),
                        fields: fields,
                        body: body
                    )
                )
            } catch {
                fileErrors.append("\(relativePath): \(error)")
            }
        }

        return Scan(pending: pending, scannedRels: scannedRels, errors: fileErrors)
    }

    // Applies each file as its own savepoint (one file = one rollback unit)
    // and reports outcomes as data — printing and exit codes are the CLI
    // surface's business, decided after the enclosing transaction commits.
    func reindexFiles(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        filePaths: [String]
    ) throws -> [ReindexOutcome] {
        var outcomes: [ReindexOutcome] = []

        try LinkLearner(brain).learn(db, now: Int(Date().timeIntervalSince1970))

        for filePath in filePaths {
            var path = URL(fileURLWithPath: (filePath as NSString).expandingTildeInPath)

            if !path.path.hasPrefix("/") {
                path = brain.layout.brainRoot.appendingPathComponent(filePath)
            }

            path = path.standardizedFileURL.resolvingSymlinksInPath()

            if !FileManager.default.fileExists(atPath: path.path) {
                outcomes.append(ReindexOutcome(filePath: filePath, result: .failure("not found")))
                continue
            }

            if brain.layout.relative(of: path) == nil {
                outcomes.append(
                    ReindexOutcome(
                        filePath: filePath,
                        result: .failure("outside brain home \(brain.layout.brainRoot.path)")
                    )
                )
                continue
            }

            let attempt = try db.savepoint {
                let noteId = try noteIndexer.reindex(db, brain, file: path)

                return (noteId: noteId, relativePath: brain.layout.relative(of: path) ?? path.path)
            }

            switch attempt {
            case .failure(let failure):
                outcomes.append(ReindexOutcome(filePath: filePath, result: .failure("\(failure)")))

            case .success(let reindexed):
                outcomes.append(
                    ReindexOutcome(
                        filePath: filePath,
                        result: .reindexed(noteId: reindexed.noteId, relativePath: reindexed.relativePath)
                    )
                )
            }
        }

        return outcomes
    }

    func reconcile(
        _ brain: BrainContext,
        _ db: StoreTransaction,
        pending: [PendingNote],
        scannedRels: Set<String>,
        rebuild: Bool,
        now: Int,
        fileErrors: [String] = []
    ) throws -> BuildResult {
        try LinkLearner(brain).learn(db, now: now)

        if rebuild {
            try SnapshotArtifactsForRebuildOperation().execute(db)
            try ClearIndexOperation().execute(db)
        }

        var seen = Set<String>()
        var errors = fileErrors
        var changed = 0
        var existingByPath: [String: IndexedNote] = [:]

        for note in try FetchIndexedNotesOperation().execute(db) {
            existingByPath[brain.layout.relativeFile(forId: note.id)] = note
        }

        // `seen` is claimed before the upsert on purpose: a file that fails to
        // project has still been observed, and orphan detection must not read
        // the absence of a successful projection as the absence of a file.
        //
        // No duplicate check: two files are two locations, and two locations are
        // two addresses. Nothing can claim an id that another file already has.
        func reconcileOne(_ note: PendingNote) throws {
            if let noteId = brain.layout.id(ofFile: note.file) { seen.insert(noteId) }

            if let previous = existingByPath[note.rel],
                previous.contentHash == note.contentHash && !rebuild {
                return
            }

            try noteIndexer.index(
                db,
                brain,
                file: note.file,
                document: note.fields,
                body: note.body,
                text: note.raw,
                now: now
            )
            changed += 1
        }

        // A note that fails is recorded and the pass carries on, so each one
        // needs a boundary of its own — an upsert is a dozen statements, and
        // half of them landing in the enclosing commit is a corrupt row, not a
        // failed note. The operation claims no atomicity; the caller that
        // swallows the failure is the one that has to ask for one.
        for note in pending {
            if case .failure(let error) = try db.savepoint({ try reconcileOne(note) }) {
                errors.append("\(note.rel): \(error)")
            }
        }

        let orphans: Set<String>
        if fileErrors.isEmpty {
            orphans = Set(
                existingByPath
                    .filter { entry in !scannedRels.contains(entry.key) }
                    .map { entry in entry.value.id }
            ).subtracting(seen)
        } else {
            orphans = []
        }

        for orphan in orphans {
            try DeleteNoteRowOperation(nid: orphan).execute(db)
        }

        if rebuild {
            try RestoreArtifactsAfterRebuildOperation().execute(db)
            try BumpCandidateGenerationOperation().execute(db)
        }

        if rebuild && !errors.isEmpty {
            throw IndexError.rebuildAborted(errors)
        }

        return BuildResult(
            count: try CountNotesOperation().execute(db),
            changed: changed,
            orphans: orphans.count,
            errors: errors
        )
    }

    // MARK: - Private
}
