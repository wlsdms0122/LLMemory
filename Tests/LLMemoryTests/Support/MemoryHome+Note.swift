//
//  MemoryHome+Note.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit

extension MemoryHome {
    // MARK: - Public
    func noteExists(_ id: String) throws -> Bool {
        try read { database in try NoteExistsOperation(nid: id).execute(database) }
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
                try database.execute(
                    sql: "INSERT INTO note_identities (id, created_at, edited_at, said_hash) VALUES (?, ?, ?, '')",
                    arguments: [noteId, now, now]
                )
                try database.execute(sql: """
                    INSERT INTO notes (id, title, summary, priority)
                    VALUES (?, ?, '', 'lazy')
                    """, arguments: [noteId, noteId])
                try IndexNoteFTSOperation(noteId: noteId, title: noteId, summary: "", body: "", sections: [])
                    .execute(database)
            }
        }
    }
    
    func reindexFile(at file: URL) throws {
        try write { database in
            _ = try NoteIndexer().reindex(StoreTransaction(database), brain, file: file, change: .byHand, at: now)
        }
    }
    
    func reindexNote(id: String) throws {
        try reindexFile(at: try indexedPath(of: id))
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
                    source: source,
                    destination: destination,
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
                .first { weighed in Set([weighed.link.source, weighed.link.destination]) == [first, second] }?
                .weight
        }
    }
}
