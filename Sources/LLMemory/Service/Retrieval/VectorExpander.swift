//
//  VectorExpander.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Finds the notes whose vectors point the same way as the centroid of a set of notes.
struct VectorExpander: Sendable {
    // MARK: - Property
    private let vectorMath = VectorMath()
    
    // MARK: - Initializer
    // MARK: - Public
    func expand(
        _ db: StoreTransaction,
        from noteIds: [String],
        limit: Int = 10,
        excluding excludedIds: Set<String> = []
    ) throws -> [VectorHit] {
        guard !noteIds.isEmpty else { return [] }
        
        let vectors = try FetchNoteVectorsOperation().execute(db)
        
        guard let centroid = centroid(noteIds.compactMap { id in vectors[id] }) else { return [] }
        
        let excluded = excludedIds.union(noteIds).union(try FetchNoteIdsOperation(stale: true).execute(db))
        
        var scored: [(id: String, score: Double)] = []
        
        for (id, vector) in vectors where !excluded.contains(id) {
            let score = vectorMath.cosine(centroid, vector)
            
            if score > 0 { scored.append((id, score)) }
        }
        
        scored.sort { lhs, rhs in lhs.score != rhs.score ? lhs.score > rhs.score : lhs.id < rhs.id }
        
        return try scored.prefix(limit).compactMap { hit in
            guard let header = try FetchNoteHeaderOperation(noteId: hit.id).execute(db) else { return nil }
            
            return VectorHit(id: hit.id, title: header.title, summary: header.summary, score: hit.score)
        }
    }
    
    // MARK: - Private
    private func centroid(_ vectors: [[Float]]) -> [Float]? {
        guard let dimension = vectors.first?.count else { return nil }
        
        var sum = [Double](repeating: 0, count: dimension)
        
        for vector in vectors {
            for index in 0..<min(dimension, vector.count) { sum[index] += Double(vector[index]) }
        }
        
        return sum.map { component in Float(component / Double(vectors.count)) }
    }
}
