//
//  NoteChange.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

/// What wrote a note's file again.
enum NoteChange: Sendable {
    /// Whoever keeps the notes, past the operations.
    case byHand
    /// An operation on the note.
    case operation
    /// An operation that gave a note or a tag another name, which the text now uses for the same thing.
    case renaming
}
