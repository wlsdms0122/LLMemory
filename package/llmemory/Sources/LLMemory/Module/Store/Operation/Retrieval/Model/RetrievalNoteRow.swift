//
//  RetrievalNoteRow.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// A note as a retrieval has it. `noteId` is the id it has now, nothing once it has ended, and `lastId` is then the last
/// it had.
struct RetrievalNoteRow: Sendable {
    // MARK: - Property
    let role: String
    let recordedId: String
    let noteId: String?
    let lastId: String?
    let words: Int?
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
