//
//  FetchRetrievalsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

/// The retrievals of the windows that ended at or after `endedFrom`, in the order they were made: those made at or after
/// `since`, or the `latest` few of some kinds.
struct FetchRetrievalsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int, [String]?, Int?)
    let endedFrom: Int
    let since: Int
    let kinds: [String]?
    let latest: Int?
    
    // MARK: - Initializer
    init(endedFrom: Int, since: Int = 0, kinds: [String]? = nil, latest: Int? = nil) {
        self.endedFrom = endedFrom
        self.since = since
        self.kinds = kinds
        self.latest = latest
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [RetrievalRow] {
        var chosen = """
            SELECT r.id FROM retrievals r JOIN activity_windows w ON w.id = r.window_id
            WHERE w.ended_at >= ? AND r.at >= ?
            """
        var arguments: [ValueConvertible?] = [endedFrom, since]
        
        if let kinds {
            chosen += " AND r.kind IN (\(kinds.map { _ in "?" }.joined(separator: ",")))"
            arguments += kinds as [ValueConvertible?]
        }
        if let latest {
            chosen += " ORDER BY r.id DESC LIMIT ?"
            arguments.append(latest)
        }
        
        let notes = try Row.fetchAll(db, sql: """
            SELECT retrieval_id, role, recorded_id, note_id, last_id, words
            FROM retrieval_notes WHERE retrieval_id IN (\(chosen)) ORDER BY id
            """, arguments: Arguments(arguments))
            .reduce(into: [Int: [RetrievalNoteRow]]()) { notes, row in
                notes[row["retrieval_id"], default: []].append(
                    RetrievalNoteRow(
                        role: row["role"],
                        recordedId: row["recorded_id"],
                        noteId: row["note_id"],
                        lastId: row["last_id"],
                        words: row["words"]
                    )
                )
            }
        
        return try Row.fetchAll(db, sql: """
            SELECT r.id, r.at, w.label, r.kind, r.text, r.is_expression, r.conditions, r.form, r.parts
            FROM retrievals r JOIN activity_windows w ON w.id = r.window_id
            WHERE r.id IN (\(chosen)) ORDER BY r.id
            """, arguments: Arguments(arguments))
            .map { row in
                RetrievalRow(
                    id: row["id"],
                    at: row["at"],
                    label: row["label"],
                    kind: row["kind"],
                    text: row["text"],
                    isExpression: row["is_expression"],
                    conditions: row["conditions"],
                    form: row["form"],
                    parts: row["parts"],
                    notes: notes[row["id"]] ?? []
                )
            }
    }
    
    // MARK: - Private
}
