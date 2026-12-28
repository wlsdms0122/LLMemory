//
//  RetrievalKind.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// The kinds of retrieval, as the record writes them.
public enum RetrievalKind: String, Encodable, Sendable {
    case search
    case related
    case neighbors
    case read
}
