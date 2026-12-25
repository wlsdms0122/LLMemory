//
//  RetrievalRow.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// A retrieval as it is stored, with the label of its window. `conditions` and `parts` are JSON.
struct RetrievalRow: Sendable {
    // MARK: - Property
    let id: Int
    let at: Int
    let label: String?
    let kind: String
    let text: String?
    let isExpression: Bool?
    let conditions: String?
    let form: String?
    let parts: String?
    let notes: [RetrievalNoteRow]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
