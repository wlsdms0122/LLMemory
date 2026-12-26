//
//  NoteIdentity.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

/// What is kept of a note besides its file and its use: when it was made, when what it says last changed, and a hash of
/// that.
struct NoteIdentity: Sendable {
    // MARK: - Property
    let id: String
    let createdAt: Int
    let editedAt: Int
    let saidHash: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
