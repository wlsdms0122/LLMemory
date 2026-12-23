//
//  NoteArtifactPolicy.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLite

public struct NoteArtifactPolicy: Sendable {
    enum Disposition {
        case reconstructable
        case preserved
        case acceptedLoss
    }
    
    // MARK: - Property
    static let identityTables = [
        "note_retrieval_terms", "ripple_flags", "note_usage",
        "candidate_dismissals", "note_source"
    ]
    static let historyTables = ["note_lifecycle_events"]
    
    static let tableDisposition: [String: Disposition] = [
        "tags": .reconstructable,
        "note_extra": .reconstructable,
        "note_actions": .reconstructable,
        "note_ref_markers": .reconstructable,
        "entity_index": .reconstructable,
        "note_links": .preserved,
        "note_retrieval_terms": .preserved,
        "ripple_flags": .preserved,
        "note_lifecycle_events": .preserved,
        "note_usage": .preserved,
        "note_source": .preserved,
        "note_vectors": .acceptedLoss,
        "candidate_dismissals": .preserved
    ]
    
    /// Links derived from a note body, so indexing the note writes them again.
    static let reconstructableLinkKinds: Set<String> = [LinkKind.reference.rawValue]
    
    // MARK: - Initializer
    // MARK: - Public
    func stage(_ table: String) -> String { "_rb_saved_\(table)" }
    
    func notReconstructableClause(
        _ column: String
    ) -> (clause: String, args: [String]) {
        let kinds = Array(Self.reconstructableLinkKinds)
        let placeholders = kinds.map { _ in "?" }.joined(separator: ", ")
        
        return ("\(column) NOT IN (\(placeholders))", kinds)
    }
    
    func moveAuthoredLinks(_ db: Database, from: String, to: String) throws {
        let (notReconstructable, kinds) = notReconstructableClause("kind")
        
        try db.execute(
            sql: "UPDATE OR IGNORE note_links SET src = ? WHERE src = ? AND \(notReconstructable)",
            arguments: Arguments([to, from] + kinds)
        )
        try db.execute(
            sql: "UPDATE OR IGNORE note_links SET dst = ? WHERE dst = ? AND \(notReconstructable)",
            arguments: Arguments([to, from] + kinds)
        )
    }

    // MARK: - Private
}
