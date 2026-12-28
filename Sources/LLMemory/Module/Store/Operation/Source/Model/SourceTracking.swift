//
//  SourceTracking.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation
import SQLiteKit

/// The `note_source` row for one note: what was observed about the files it was written from, including whether they
/// have drifted. What the note declares is kept in its frontmatter.
struct SourceTracking: Sendable {
    // MARK: - Property
    let noteId: String
    let sourceHash: String?
    let declarationHash: String?
    let stale: Bool
    
    // MARK: - Initializer
    init(_ row: Row) {
        noteId = row["note_id"]
        sourceHash = row["source_hash"] as String?
        declarationHash = row["decl_hash"] as String?
        stale = (row["source_stale"] as Int? ?? 0) == 1
    }
    
    // MARK: - Public
    // MARK: - Private
}
