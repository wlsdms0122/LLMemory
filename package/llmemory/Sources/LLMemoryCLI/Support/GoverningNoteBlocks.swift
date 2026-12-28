//
//  GoverningNoteBlocks.swift
//  LLMemoryCLI
//
//  Created by JSilver on 12/23/26.
//

import LLMemory

/// The plain rendering of the notes given beside an answer.
struct GoverningNoteBlocks {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func blocks(of notes: [GoverningNote]) -> [PlainBlock] {
        guard !notes.isEmpty else { return [] }
        
        return [
            .text("\ngoverned by:"),
            .table(
                notes.map { note in [note.id, note.title, note.summary] },
                headers: ["id", "title", "summary"]
            )
        ]
    }
    
    // MARK: - Private
}
