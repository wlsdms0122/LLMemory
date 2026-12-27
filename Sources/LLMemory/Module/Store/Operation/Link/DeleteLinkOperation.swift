//
//  DeleteLinkOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

struct DeleteLinkOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String)
    
    let source: String
    let destination: String
    let kind: String
    
    // MARK: - Initializer
    init(source: String, destination: String, kind: String) {
        self.source = source
        self.destination = destination
        self.kind = kind
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "DELETE FROM note_links WHERE src = ? AND dst = ? AND kind = ?",
            arguments: [source, destination, kind]
        )
    }
    
    // MARK: - Private
}
