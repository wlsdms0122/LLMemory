//
//  RetrievedNote.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// A note that a retrieval had, under the id it had then.
struct RetrievedNote: Sendable {
    // MARK: - Property
    let id: String
    let role: RetrievalNoteRole
    /// How many words the opening gave, of a note that was opened.
    let words: Int?
    
    // MARK: - Initializer
    init(_ id: String, _ role: RetrievalNoteRole, words: Int? = nil) {
        self.id = id
        self.role = role
        self.words = words
    }
    
    // MARK: - Public
    // MARK: - Private
}
