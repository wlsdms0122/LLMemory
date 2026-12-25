//
//  RetrievalNoteRole.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// What a note is to the retrieval that names it.
enum RetrievalNoteRole: String, Sendable {
    /// The one whose neighbors were asked for.
    case anchor
    case matched
    case linked
    /// Neither matched nor reached by a link, and near by the vectors.
    case vector
    case neighbor
    case opened
}
