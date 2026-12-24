//
//  FetchRetrievalTermsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct FetchRetrievalTermsOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (RetrievalTermStatus, [String]?)
    let status: RetrievalTermStatus
    let noteIds: [String]?
    
    // MARK: - Initializer
    init(status: RetrievalTermStatus, noteIds: [String]? = nil) {
        self.status = status
        self.noteIds = noteIds
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [RetrievalTerm] {
        var sql = "SELECT note_id, kind, term, provenance FROM note_retrieval_terms WHERE status = ? AND \(Policy.present("note_id"))"
        var arguments: [ValueConvertible?] = [status.rawValue]
        
        if let noteIds {
            sql += " AND note_id IN (\(noteIds.map { _ in "?" }.joined(separator: ",")))"
            arguments.append(contentsOf: noteIds)
        }
        
        sql += " ORDER BY note_id, kind, term"
        
        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments)).map { row in
            RetrievalTerm(
                noteId: row["note_id"],
                kind: row["kind"],
                term: row["term"],
                provenance: row["provenance"]
            )
        }
    }
    
    // MARK: - Private
}
