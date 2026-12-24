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
    
    let src: String
    let dst: String
    let kind: String
    
    // MARK: - Initializer
    init(src: String, dst: String, kind: String) {
        self.src = src
        self.dst = dst
        self.kind = kind
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(
            sql: "DELETE FROM note_links WHERE src = ? AND dst = ? AND kind = ?",
            arguments: [src, dst, kind]
        )
    }
    
    // MARK: - Private
}
