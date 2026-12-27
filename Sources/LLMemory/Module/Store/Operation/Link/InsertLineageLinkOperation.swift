//
//  InsertLineageLinkOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct InsertLineageLinkOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, LinkKind, Int)
    let source: String
    let destination: String
    let kind: LinkKind
    let now: Int
    
    // MARK: - Initializer
    init(source: String, destination: String, kind: LinkKind, now: Int) {
        self.source = source
        self.destination = destination
        self.kind = kind
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        guard let (first, second) = kind.endpoints(source: source, destination: destination) else { return }
        
        try db.execute(sql: """
            INSERT OR IGNORE INTO note_links
              (src, dst, kind, created_at)
            VALUES (?, ?, ?, ?)
            """, arguments: [first, second, kind.rawValue, now])
    }
    
    // MARK: - Private
}
