//
//  NoteArtifactPolicy.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

public struct NoteArtifactPolicy: Sendable {
    // MARK: - Property
    /// Links derived from a note body, so indexing the note writes them again.
    static let reconstructableLinkKinds: Set<String> = [LinkKind.reference.rawValue]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
