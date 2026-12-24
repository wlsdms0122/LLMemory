//
//  AddLinkOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Writes a link unless it is already there.
struct AddLinkOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = LinkRow
    
    let link: LinkRow
    
    // MARK: - Initializer
    init(_ link: LinkRow) {
        self.link = link
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        guard link.src != link.dst else { return }
        
        try db.execute(sql: """
            INSERT OR IGNORE INTO note_links (src, dst, kind, strength, strengthened_at, created_at, provenance)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """, arguments: [
                link.src, link.dst, link.kind, link.strength, link.strengthenedAt, link.createdAt, link.provenance
            ])
    }
    
    // MARK: - Private
}
