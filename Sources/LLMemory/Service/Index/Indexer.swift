//
//  Indexer.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Brings the index to what the files of the cortex say.
public struct Indexer: Sendable {
    public struct BuildResult: Sendable {
        // MARK: - Property
        public let count: Int
        public let changed: Int
        /// The notes that were known before and whose files are away now.
        public let away: Int
        /// Every line that says nothing, by path and then by line, whether or not its file changed.
        public let faults: [NoteFileFault]
        /// The Markdown files that are at no note's place.
        public let strays: [String]
        
        /// What there is to mend, a line each, by path and then by line.
        public var errors: [String] {
            let named = faults.map { fault in (path: fault.path, text: fault.description) }
                + strays.map { path in (path: path, text: "\(path): no note's place, so it is no note") }
            
            return named
                .sorted { lhs, rhs in lhs.path.utf8.lexicographicallyPrecedes(rhs.path.utf8) }
                .map(\.text)
        }
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    public struct ReindexOutcome: Sendable {
        public enum Result: Sendable {
            case reindexed(noteId: String, relativePath: String, faults: [NoteFileFault])
            case failure(String)
        }
        
        // MARK: - Property
        public let filePath: String
        public let result: Result
        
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
    /// The caller holds the write lock. The files are read outside the transaction.
    func buildLocked(
        _ connection: StoreConnection,
        _ brain: BrainContext,
        rebuild: Bool = false
    ) throws -> BuildResult {
        let scan = try scan(brain)
        
        return try connection.write { db in
            try reconcile(brain, db, scan: scan, rebuild: rebuild, now: Int(Date().timeIntervalSince1970))
        }
    }
    
    /// Reads every file. It throws when one cannot be read, since a note left out would be taken for one that is away.
    func scan(_ brain: BrainContext) throws -> CorpusScan {
        var notes: [ScannedNote] = []
        var strays: [String] = []
        
        for (file, relativePath) in try brain.layout.scanNotes() {
            if let id = brain.layout.id(ofFile: file) {
                notes.append(try scan(file, id: id, relativePath: relativePath))
            } else {
                strays.append(relativePath)
            }
        }
        
        return CorpusScan(notes: notes, strays: strays)
    }
    
    /// Reads each file by itself. One that cannot be read is told of in its outcome and leaves the others as they are.
    func reindexFiles(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        filePaths: [String]
    ) throws -> [ReindexOutcome] {
        let now = Int(Date().timeIntervalSince1970)
        
        try LinkLearner(brain).learn(db, now: now)
        
        return try filePaths.map { filePath in
            let attempt = try db.savepoint {
                let note = try scan(at: filePath, brain)
                
                try index(note, db, brain, now: now)
                
                return note
            }
            
            return switch attempt {
            case let .failure(error):
                ReindexOutcome(filePath: filePath, result: .failure("\(error)"))
            
            case let .success(note):
                ReindexOutcome(
                    filePath: filePath,
                    result: .reindexed(noteId: note.id, relativePath: note.relativePath, faults: note.faults)
                )
            }
        }
    }
    
    /// Makes the notes those of the scan. What is kept of a note whose file is not in it waits for the file. A file that
    /// holds what it held is not projected again unless `rebuild` asks.
    func reconcile(
        _ brain: BrainContext,
        _ db: StoreTransaction,
        scan: CorpusScan,
        rebuild: Bool,
        now: Int
    ) throws -> BuildResult {
        try LinkLearner(brain).learn(db, now: now)
        
        let known = Set(try FetchNoteIdsOperation().execute(db))
        
        if rebuild { try ClearIndexOperation().execute(db) }
        
        let indexed = Dictionary(
            uniqueKeysWithValues: try FetchIndexedNotesOperation().execute(db).map { note in (note.id, note.contentHash) }
        )
        let changed = scan.notes.filter { note in indexed[note.id] != note.contentHash }
        let away = known.subtracting(scan.notes.map(\.id))
        
        for note in changed { try index(note, db, brain, now: now) }
        for noteId in away { try DeleteNoteRowOperation(nid: noteId).execute(db) }
        
        if rebuild { try BumpCandidateGenerationOperation().execute(db) }
        
        return BuildResult(
            count: try CountNotesOperation().execute(db),
            changed: changed.count,
            away: away.count,
            faults: scan.notes.flatMap(\.faults),
            strays: scan.strays
        )
    }
    
    // MARK: - Private
    private func scan(at filePath: String, _ brain: BrainContext) throws -> ScannedNote {
        let url = URL(
            fileURLWithPath: (filePath as NSString).expandingTildeInPath,
            relativeTo: brain.layout.brainRoot
        )
            .standardizedFileURL
        // A path that goes to the brain by another way is resolved, but for the file, which is read at its own place.
        let file = brain.layout.relative(of: url) == nil
            ? url.deletingLastPathComponent().resolvingSymlinksInPath().appendingPathComponent(url.lastPathComponent)
            : url
        
        return try scan(
            file,
            id: try brain.requireNoteId(of: file),
            relativePath: try brain.layout.requireRelative(of: file)
        )
    }
    
    private func scan(_ file: URL, id: String, relativePath: String) throws -> ScannedNote {
        let contents = try noteFile.contents(of: file)
        
        return ScannedNote(
            id: id,
            file: file,
            relativePath: relativePath,
            contentHash: noteFile.contentHash(contents),
            reading: frontmatter.read(contents)
        )
    }
    
    private func index(_ note: ScannedNote, _ db: StoreTransaction, _ brain: BrainContext, now: Int) throws {
        try noteIndexer.index(
            db,
            brain,
            file: note.file,
            reading: note.reading,
            contentHash: note.contentHash,
            change: .byHand,
            now: now
        )
    }
}
