//
//  ScannedNote.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// A note's file as it was read.
struct ScannedNote: Sendable {
    // MARK: - Property
    let id: String
    let file: URL
    let relativePath: String
    let contentHash: String
    let reading: NoteReading
    
    var faults: [NoteFileFault] {
        reading.faults.map { fault in NoteFileFault(path: relativePath, fault: fault) }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
