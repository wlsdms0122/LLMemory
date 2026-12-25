//
//  NoteArtifactPolicy.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

public struct NoteArtifactPolicy: Sendable {
    enum Disposition {
        case reconstructable
        case preserved
        case acceptedLoss
    }
    
    // MARK: - Property
    static let tableDisposition: [String: Disposition] = [
        "tags": .reconstructable,
        "note_extra": .reconstructable,
        "note_actions": .reconstructable,
        "note_entities": .reconstructable,
        "note_entries": .reconstructable,
        "note_ref_markers": .reconstructable,
        "note_links": .preserved,
        "note_retrieval_terms": .preserved,
        "ripple_flags": .preserved,
        "note_lifecycle_events": .preserved,
        "note_usage": .preserved,
        "note_source": .preserved,
        "note_reading_costs": .preserved,
        "note_vectors": .acceptedLoss,
        "candidate_dismissals": .preserved
    ]
    
    /// Links derived from a note body, so indexing the note writes them again.
    static let reconstructableLinkKinds: Set<String> = [LinkKind.reference.rawValue]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
