//
//  RequestJournal.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Foundation

/// What the files of a brain were before the request that is being written. A transaction takes back rows by itself, and
/// this is what takes back files with them when the process is gone.
///
/// The commit decides for both. A request writes the id of its journal in its own transaction, so the id being in the
/// database says that the request was kept.
struct RequestJournal: Sendable {
    // MARK: - Property
    private let file: URL
    private let root: URL
    private let writer: AtomicFileWriter
    
    var isPresent: Bool { FileManager.default.fileExists(atPath: file.path) }
    
    // MARK: - Initializer
    init(file: URL, root: URL, writer: AtomicFileWriter) {
        self.file = file
        self.root = root
        self.writer = writer
    }
    
    // MARK: - Public
    /// Begins a journal and gives its id.
    func begin() throws -> String {
        let id = UUID().uuidString
        
        try line(of: id).write(to: file)
        
        return id
    }
    
    /// Keeps what was at a path. It has to be done before anything is written there.
    func record(_ snapshot: FileSnapshot, at path: String) throws {
        let handle = try FileHandle(forWritingTo: file)
        
        defer { try? handle.close() }
        
        try handle.seekToEnd()
        try handle.write(contentsOf: line(of: RequestJournalEntry(path: path, content: snapshot.content)))
    }
    
    /// Ends the journal. Unless the id that was kept is its own, every file is first put back. That can be done again
    /// from the start when it is itself cut short.
    func settle(kept: String?) throws {
        // What follows the last line feed was cut short, and nothing was written yet to the place it is of.
        let lines = try Data(contentsOf: file)
            .split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            .dropLast()
        
        if let id = lines.first, try JSONDecoder().decode(String.self, from: id) != kept {
            for line in lines.dropFirst() {
                try putBack(JSONDecoder().decode(RequestJournalEntry.self, from: line))
            }
        }
        
        try writer.removeTemporaryFile()
        try end()
    }
    
    func end() throws {
        try FileManager.default.removeItem(at: file)
    }
    
    // MARK: - Private
    private func line(of value: some Encodable) throws -> Data {
        try JSONEncoder().encode(value) + Data("\n".utf8)
    }
    
    private func putBack(_ entry: RequestJournalEntry) throws {
        do {
            try FileSnapshot(file: root.appendingPathComponent(entry.path), content: entry.content)
                .restore(with: writer)
        } catch {
            throw RequestJournalError.notPutBack(path: entry.path, reason: error.localizedDescription)
        }
    }
}
