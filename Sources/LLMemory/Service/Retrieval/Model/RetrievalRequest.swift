//
//  RetrievalRequest.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// What a retrieval asked for. A question has its conditions, and its text unless it was for neighbors. A reading has its
/// form, and the headings when it was for parts.
struct RetrievalRequest: Sendable {
    // MARK: - Property
    let kind: RetrievalKind
    let text: String?
    let isExpression: Bool?
    let conditions: RetrievalConditions?
    let form: ReadingForm?
    let parts: [String]?
    
    // MARK: - Initializer
    init(
        kind: RetrievalKind,
        text: String? = nil,
        isExpression: Bool? = nil,
        conditions: RetrievalConditions? = nil,
        form: ReadingForm? = nil,
        parts: [String]? = nil
    ) {
        self.kind = kind
        self.text = text
        self.isExpression = isExpression
        self.conditions = conditions
        self.form = form
        self.parts = parts
    }
    
    // MARK: - Public
    static func search(_ text: String, isExpression: Bool, _ conditions: RetrievalConditions) -> RetrievalRequest {
        RetrievalRequest(kind: .search, text: text, isExpression: isExpression, conditions: conditions)
    }
    
    static func related(_ text: String, kind: LinkKind?) -> RetrievalRequest {
        RetrievalRequest(
            kind: .related,
            text: text,
            isExpression: false,
            conditions: RetrievalConditions(kind: kind?.rawValue)
        )
    }
    
    static func neighbors(limit: Int) -> RetrievalRequest {
        RetrievalRequest(kind: .neighbors, conditions: RetrievalConditions(limit: limit))
    }
    
    static func read(_ form: ReadingForm, parts: [String]? = nil) -> RetrievalRequest {
        RetrievalRequest(kind: .read, form: form, parts: parts)
    }
    
    // MARK: - Private
}
