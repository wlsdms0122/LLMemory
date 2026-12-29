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
    typealias Parameter = (FTSMatch, [String], [String], Int?, Bool, Int)
    let match: FTSMatch
    let tags: [String]
    let excludeTags: [String]
    let sinceTs: Int?
    let includeStale: Bool
    let limit: Int
    
    // MARK: - Initializer
    init(
        match: FTSMatch,
        tags: [String] = [],
        excludeTags: [String] = [],
        sinceTs: Int? = nil,
        includeStale: Bool = false,
        limit: Int
    ) {
        self.match = match
        self.tags = tags
        self.excludeTags = excludeTags
        self.sinceTs = sinceTs
        self.includeStale = includeStale
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [SearchRow] {
        guard let query = match.query else { return [] }
        
        var sql = """
            \(SearchRow.projectionSQL) FROM (\(query.sql)) f
             JOIN note_entries e ON e.id = f.entry
             JOIN notes n ON n.id = e.note_id
             LEFT JOIN note_usage u ON u.note_id = n.id
             WHERE 1
            """
        var arguments: [ValueConvertible?] = query.arguments
        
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
            throw match.rejection ?? error
        }
    }
    
    // MARK: - Private
}
