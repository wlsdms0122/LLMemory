//
//  LinkSiblingsOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct LinkSiblingsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = ([String], Int)
    let ids: [String]
    let now: Int
    
    // MARK: - Initializer
    init(ids: [String], now: Int) {
        self.ids = ids
        self.now = now
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        let sorted = ids.sorted()
        
        guard sorted.count >= 2 else { return }
        
        for (index, left) in sorted.enumerated() {
            for right in sorted.dropFirst(index + 1) {
                guard let (source, destination) = LinkKind.sibling.endpoints(source: left, destination: right) else {
                    continue
                }
                
                try db.execute(sql: """
                    INSERT OR IGNORE INTO note_links
                      (src, dst, kind, created_at)
                    VALUES (?, ?, ?, ?)
                    """, arguments: [source, destination, LinkKind.sibling.rawValue, now])
            }
        }
    }
    
    // MARK: - Private
}
