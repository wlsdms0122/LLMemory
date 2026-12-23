//
//  FetchLinksOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

struct FetchLinksOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = LinkKind?
    let kind: LinkKind?
    
    // MARK: - Initializer
    init(kind: LinkKind? = nil) {
        self.kind = kind
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [LinkRow] {
        var sql = "SELECT src, dst, kind, weight, provenance FROM note_links"
        var arguments: [ValueConvertible?] = []
        
        if let kind {
            sql += " WHERE kind = ?"
            arguments.append(kind.rawValue)
        }
        
        sql += " ORDER BY src, dst, kind"
        
        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments)).map { row in
            LinkRow(
                src: row["src"],
                dst: row["dst"],
                kind: row["kind"],
                weight: row["weight"],
                provenance: row["provenance"]
            )
        }
    }
    
    // MARK: - Private
}
