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
    /// How much of an edge two notes with identical tags get when nothing stronger links them.
    private static let tagAffinity = 0.3
    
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
        let ppmi = vectorMath.computePPMI(try affinity(db, noteIds: noteIds, at: now), n: noteCount)
        let projection = try vectorMath.truncatedSVD(ppmi, n: noteCount, k: rank)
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
    /// The symmetric note-by-note matrix, row-major: link weights, with shared tags as the floor.
    private func affinity(_ db: StoreTransaction, noteIds: [String], at now: Int) throws -> [Double] {
        let noteCount = noteIds.count
        let indexById = Dictionary(uniqueKeysWithValues: noteIds.enumerated().map { index, id in (id, index) })
        var matrix = [Double](repeating: 0, count: noteCount * noteCount)
        
        for pair in try links.pairs(db, at: now) {
            guard let source = indexById[pair.first], let destination = indexById[pair.second] else { continue }
            
            matrix[source * noteCount + destination] += pair.weight
            matrix[destination * noteCount + source] += pair.weight
        }
        
        let tagsByNote = try FetchTagsByNoteOperation(noteIds: noteIds).execute(db)
        let tags = noteIds.map { id in Set(tagsByNote[id] ?? []) }
        
        for left in 0..<noteCount where !tags[left].isEmpty {
            for right in (left + 1)..<noteCount where !tags[right].isEmpty {
                let shared = tags[left].intersection(tags[right]).count
                
                if shared == 0 { continue }
                
                let jaccard = Double(shared) / Double(tags[left].union(tags[right]).count)
                let floor = jaccard * Self.tagAffinity
                
                if matrix[left * noteCount + right] < floor {
                    matrix[left * noteCount + right] = floor
                    matrix[right * noteCount + left] = floor
                }
            }
        }
        
        return matrix
    }
}
