//
//  UpsertLinkOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// Writes a link, or the strength of one that is already there. When it was made and by whom stay as first written.
struct UpsertLinkOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = LinkRow
    
    let link: LinkRow
    
    // MARK: - Initializer
    init(_ link: LinkRow) {
        self.link = link
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO note_links (src, dst, kind, strength, strengthened_at, created_at, provenance)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(src, dst, kind) DO UPDATE SET
              strength = excluded.strength,
              strengthened_at = excluded.strengthened_at
            """, arguments: [
                link.source, link.destination, link.kind, link.strength, link.strengthenedAt, link.createdAt, link.provenance
            ])
    }
    
    // MARK: - Private
}
