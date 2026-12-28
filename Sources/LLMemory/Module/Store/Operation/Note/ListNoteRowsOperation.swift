//
//  ListNoteRowsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct ListNoteRowsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = NoteListFilter
    let filter: NoteListFilter
    
    
    // MARK: - Initializer
    init(_ filter: NoteListFilter) {
        self.filter = filter
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [NoteListRow] {
        var clauses: [String] = []
        var arguments: [ValueConvertible?] = []
        
        if let priority = filter.priority {
            clauses.append("n.priority = ?")
            arguments.append(priority)
        }
        
        let (tagClause, tagArguments) = try TagFilter.clause(db, tags: filter.tags)
        
        if !tagClause.isEmpty {
            clauses.append(tagClause)
            arguments.append(contentsOf: tagArguments)
        }
        
        for field in filter.fields {
            var clause = "EXISTS (SELECT 1 FROM note_extra x"
                + " WHERE x.note_id = n.id AND x.key = ?"
            
            arguments.append(field.key)
            
            if let value = field.value {
                clause += " AND x.value = ?"
                arguments.append(value)
            }
            
            clauses.append(clause + ")")
        }
        
        // A stale note governs nothing, whatever it names.
        for action in filter.actions {
            clauses.append(
                Policy.fresh() + " AND EXISTS (SELECT 1 FROM note_actions a WHERE a.note_id = n.id AND a.action = ?)"
            )
            arguments.append(action)
        }
        
        if filter.stale { clauses.append("n.stale = 1") }
        if filter.sourceStale { clauses.append("s.source_stale = 1") }
        
        var sql = """
            SELECT n.id, n.title, n.summary, n.priority, n.stale,
                   COALESCE(s.source_stale, 0) AS source_stale,
                   i.created_at, i.edited_at
            FROM notes n JOIN note_identities i ON i.id = n.id
                         LEFT JOIN note_source s ON s.note_id = n.id
            \(clauses.isEmpty ? "" : "WHERE \(clauses.joined(separator: " AND "))")
            ORDER BY n.id
            """
        
        if let limit = filter.limit { sql += " LIMIT \(limit)" }
        
        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments))
            .map { row in
                NoteListRow(
                    id: row["id"],
                    title: row["title"],
                    summary: row["summary"] as String?,
                    priority: row["priority"],
                    stale: (row["stale"] as Int? ?? 0) != 0,
                    sourceStale: (row["source_stale"] as Int? ?? 0) != 0,
                    createdAt: row["created_at"],
                    editedAt: row["edited_at"]
                )
            }
    }
    
    // MARK: - Private
}
