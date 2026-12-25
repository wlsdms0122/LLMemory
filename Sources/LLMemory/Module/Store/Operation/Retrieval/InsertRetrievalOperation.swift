//
//  InsertRetrievalOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import SQLiteKit

struct InsertRetrievalOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int, String, String?, Bool?, String?, String?, String?)
    let windowId: Int
    let at: Int
    let kind: String
    let text: String?
    let isExpression: Bool?
    let conditions: String?
    let form: String?
    let parts: String?
    
    // MARK: - Initializer
    init(
        windowId: Int,
        at: Int,
        kind: String,
        text: String?,
        isExpression: Bool?,
        conditions: String?,
        form: String?,
        parts: String?
    ) {
        self.windowId = windowId
        self.at = at
        self.kind = kind
        self.text = text
        self.isExpression = isExpression
        self.conditions = conditions
        self.form = form
        self.parts = parts
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> Int {
        try db.execute(sql: """
            INSERT INTO retrievals (window_id, at, kind, text, is_expression, conditions, form, parts)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """, arguments: [windowId, at, kind, text, isExpression, conditions, form, parts])
        
        return Int(db.lastInsertedRowID)
    }
    
    // MARK: - Private
}
