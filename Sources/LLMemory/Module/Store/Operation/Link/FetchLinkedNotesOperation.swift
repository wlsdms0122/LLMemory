//
//  FetchLinkedNotesOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// The notes one link away, a row for each link that reaches one.
struct FetchLinkedNotesOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = ([String], LinkKind?, Double, Double)
    let noteIds: [String]
    let kind: LinkKind?
    let minWeight: Double
    let siblingDiscount: Double
    
    // MARK: - Initializer
    init(noteIds: [String], kind: LinkKind? = nil, minWeight: Double, siblingDiscount: Double) {
        self.noteIds = noteIds
        self.kind = kind
        self.minWeight = minWeight
        self.siblingDiscount = siblingDiscount
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [ExpandedNote] {
        let placeholders = noteIds.map { _ in "?" }.joined(separator: ",")
        var sql = """
            SELECT n.id, n.title, n.summary, l.weight,
                   \(LinkRanking.weightSQL("l", siblingDiscount: siblingDiscount)) AS rank_w
            FROM note_links l
            JOIN notes n ON n.id = CASE WHEN l.src IN (\(placeholders)) THEN l.dst ELSE l.src END
            WHERE (l.src IN (\(placeholders)) OR l.dst IN (\(placeholders)))
              AND l.weight >= ?
              AND \(Policy.surface())
            """
        var arguments: [ValueConvertible?] = noteIds + noteIds + noteIds
        arguments.append(minWeight)
        
        if let kind {
            sql += " AND l.kind = ?"
            arguments.append(kind.rawValue)
        }
        
        return try Row.fetchAll(db, sql: sql, arguments: Arguments(arguments)).map { row in
            ExpandedNote(
                id: row["id"],
                title: row["title"],
                summary: row["summary"],
                weight: row["weight"],
                rankWeight: row["rank_w"]
            )
        }
    }
    
    // MARK: - Private
}
