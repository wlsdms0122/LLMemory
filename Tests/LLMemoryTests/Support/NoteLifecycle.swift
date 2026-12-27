//
//  NoteLifecycle.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit

/// Makes notes with tags, and reads what is kept of the tags.
struct NoteLifecycle {
    // MARK: - Property
    private let home: MemoryHome
    
    private let frontmatter = Frontmatter()
    
    // MARK: - Initializer
    init(_ home: MemoryHome) {
        self.home = home
    }
    
    // MARK: - Public
    @discardableResult
    func create(_ noteId: String, tags: [String] = ["flow"]) -> OperationsResult {
        home.createNote(
            id: noteId,
            title: "test \(noteId)",
            summary: "test note \(noteId)",
            tags: tags,
            content: "# \(noteId)\n\nbody for \(noteId)\n"
        )
    }
    
    func tags(of noteId: String) throws -> Set<String> {
        try home.read { database in
            Set(try String.fetchAll(
                database,
                sql: "SELECT tag FROM tags WHERE note_id = ?",
                arguments: [noteId]
            ))
        }
    }
    
    func tagUseCount(_ tag: String) throws -> Int {
        try home.read { database in
            try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM tags WHERE tag = ?", arguments: [tag]) ?? 0
        }
    }
    
    func canonical(ofAlias alias: String) throws -> String? {
        try home.read { database in
            try String.fetchOne(
                database,
                sql: "SELECT canonical FROM tag_aliases WHERE alias = ?",
                arguments: [alias]
            )
        }
    }
    
    func frontmatterTags(of noteId: String) throws -> [String] {
        let text = try home.bodyText(of: noteId)
        let (fields, _) = try frontmatter.parse(text)
        
        return fields.tags
    }
    
    // MARK: - Private
}
