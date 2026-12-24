//
//  TagFilter.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation
import SQLiteKit

// What "this note carries this tag" means in SQL, decided once. A note has its tags as its file writes them, so an
// alias is taken for the tag it stands for here, on both sides.
enum TagFilter {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    static func clause(
        _ db: Database,
        tags: [String],
        negated: Bool = false
    ) throws -> (clause: String, arguments: [String]) {
        let written = "COALESCE((SELECT a.canonical FROM tag_aliases a WHERE a.alias = t.tag), t.tag)"
        
        guard !tags.isEmpty else { return ("", []) }

        let canonical = try tags.map { tag in
            try CanonicalizeTagOperation(tag: tag).execute(db)
        }

        if negated {
            let placeholders = canonical.map { _ in "?" }.joined(separator: ",")

            return (
                "NOT EXISTS (SELECT 1 FROM tags t WHERE t.note_id = n.id"
                    + " AND \(written) IN (\(placeholders)))",
                canonical
            )
        }

        // Each tag gets its own EXISTS: a note carries all of them or it is
        // not a match, which one IN over the set would not say.
        let clauses = canonical.map { _ in
            "EXISTS (SELECT 1 FROM tags t WHERE t.note_id = n.id AND \(written) = ?)"
        }

        return (clauses.joined(separator: " AND "), canonical)
    }

    // MARK: - Private
}
