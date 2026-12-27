//
//  LoggedQuery.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

/// A text that was asked, with what it takes to ask it again.
struct LoggedQuery: Sendable {
    // MARK: - Property
    let text: String
    let request: RetrievalRequest
    
    // MARK: - Initializer
    /// Nothing for a retrieval that has no text, or of a kind this build does not know.
    init?(_ row: RetrievalRow) {
        guard let text = row.text, !text.isEmpty, let request = RetrievalRequest(row) else { return nil }
        
        self.text = text
        self.request = request
    }
    
    // MARK: - Public
    // MARK: - Private
}
