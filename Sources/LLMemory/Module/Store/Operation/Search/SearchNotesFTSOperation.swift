//
//  SearchNotesFTSOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct SearchNotesFTSOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (FTSMatch, FTSBoost?, [String], [String], Int?, Bool, Int)
    let match: FTSMatch
    let boost: FTSBoost?
    let tags: [String]
    let excludeTags: [String]
    let sinceTs: Int?
    let includeStale: Bool
    let limit: Int
    
    // MARK: - Initializer
    init(
        match: FTSMatch,
        boost: FTSBoost? = nil,
        tags: [String] = [],
        excludeTags: [String] = [],
        sinceTs: Int? = nil,
        includeStale: Bool = false,
        limit: Int
    ) {
        self.match = match
        self.boost = boost
        self.tags = tags
        self.excludeTags = excludeTags
        self.sinceTs = sinceTs
        self.includeStale = includeStale
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [SearchRow] {
        guard let expression = match.expression else { return [] }
        
        var sql = ""
        var arguments: [ValueConvertible?] = []
        
        if let boost, let boosting = boost.match.expression {
            sql += "WITH boost AS MATERIALIZED (SELECT rowid AS entry, rank AS score FROM notes_fts WHERE notes_fts MATCH ?) "
            sql += SearchRow.projectionSQL(rank: "f.rank + ? * COALESCE(b.score, 0)")
            sql += " FROM notes_fts f LEFT JOIN boost b ON b.entry = f.rowid"
            arguments += [boosting, boost.weight]
        } else {
            sql += SearchRow.projectionSQL() + " FROM notes_fts f"
        }
        
        sql += """
             JOIN note_entries e ON e.id = f.rowid
             JOIN notes n ON n.id = e.note_id
             LEFT JOIN note_usage u ON u.note_id = n.id
             WHERE notes_fts MATCH ?
            """
        arguments.append(expression)
        
        for (clause, tagArguments) in [
            try TagFilter.clause(db, tags: tags),
            try TagFilter.clause(db, tags: excludeTags, negated: true)
        ] where !clause.isEmpty {
            sql += " AND \(clause)"
            arguments.append(contentsOf: tagArguments)
        }
        
        if let sinceTs {
            sql += " AND COALESCE(u.last_retrieved_at, 0) >= ?"
            arguments.append(sinceTs)
        }
        
        if !includeStale {
            sql += " AND \(Policy.fresh())"
        }
        
        sql += SearchRow.aggregationSQL
        arguments.append(limit)
        
        do {
            return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments)).map(SearchRow.init)
        } catch {
            throw match.rejection(expression) ?? error
        }
    }
    
    // MARK: - Private
}
