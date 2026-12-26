//
//  VectorIndexer.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Builds a vector for every fresh note from the link graph and shared tags: PPMI of the weighted adjacency, projected
/// by a truncated SVD.
struct VectorIndexer: Sendable {
    // MARK: - Property
    /// The ceiling on the factorisation rank. A build takes the lower of this and what the corpus can support.
    private let dimension: Int
    private let links: LinkReader
    private let vectorMath = VectorMath()
    
    // MARK: - Initializer
    init(dimension: Int, plasticity: LinkPlasticity) {
        self.dimension = dimension
        links = LinkReader(plasticity: plasticity)
    }
    
    // MARK: - Public
    @discardableResult
    func build(_ db: StoreTransaction) throws -> VectorBuildResult {
        let now = Int(Date().timeIntervalSince1970)
        let noteIds = try FetchNoteIdsOperation(stale: false).execute(db)
        let noteCount = noteIds.count
        
        guard noteCount >= 2 else {
            return VectorBuildResult(
                noteCount: noteCount,
                dim: 0,
                builtAt: now,
                skipped: true,
                reason: "too few notes (\(noteCount))"
            )
        }
        
        let rank = min(dimension, noteCount - 1)
        let affinity = try affinity(db, noteIds: noteIds, at: now)
        let projection = try BlockKrylovSolver()
            .projection(of: vectorMath.ppmi(count: noteCount, row: affinity.row), rank: rank)
        var vectors: [String: [Float]] = [:]
        
        for (index, noteId) in noteIds.enumerated() {
            vectors[noteId] = projection[(index * rank)..<((index + 1) * rank)].map { value in Float(value) }
        }
        
        try ReplaceNoteVectorsOperation(vectors: vectors, dimension: rank, builtAt: now).execute(db)
        
        return VectorBuildResult(
            noteCount: noteCount,
            dim: rank,
            builtAt: now,
            skipped: false,
            reason: ""
        )
    }
    
    // MARK: - Private
    private func affinity(_ db: StoreTransaction, noteIds: [String], at now: Int) throws -> NoteAffinity {
        let places = Dictionary(uniqueKeysWithValues: noteIds.enumerated().map { place, id in (id, place) })
        let tagsByNote = try FetchTagsByNoteOperation(noteIds: noteIds).execute(db)
        
        return NoteAffinity(
            tags: noteIds.map { id in Set(tagsByNote[id] ?? []) },
            links: try links.pairs(db, at: now).compactMap { pair in
                guard let first = places[pair.first], let second = places[pair.second] else { return nil }
                
                return (first: first, second: second, weight: pair.weight)
            }
        )
    }
}
