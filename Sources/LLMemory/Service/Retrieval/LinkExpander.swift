//
//  LinkExpander.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Walks the link graph outward from a set of notes and keeps the strongest link each note was reached by.
struct LinkExpander: Sendable {
    // MARK: - Property
    let plasticity: LinkPlasticity
    let siblingDiscount: Double
    
    // MARK: - Initializer
    // MARK: - Public
    func expand(
        _ db: StoreTransaction,
        from noteIds: [String],
        hops: Int = 1,
        limit: Int = 10,
        kind: LinkKind? = nil
    ) throws -> [ExpandedNote] {
        let now = Int(Date().timeIntervalSince1970)
        var reached: [String: ExpandedNote] = [:]
        var visited = Set(noteIds)
        var frontier = visited
        
        for _ in 0..<hops where !frontier.isEmpty {
            let notes = try step(db, from: frontier, kind: kind, at: now).filter { note in !visited.contains(note.id) }
            
            for note in notes where note.rankWeight > reached[note.id]?.rankWeight ?? -.infinity {
                reached[note.id] = note
            }
            
            frontier = Set(notes.map(\.id))
            visited.formUnion(frontier)
        }
        
        return Array(
            reached.values
                .sorted { lhs, rhs in
                    lhs.rankWeight != rhs.rankWeight ? lhs.rankWeight > rhs.rankWeight : lhs.id < rhs.id
                }
                .prefix(limit)
        )
    }
    
    // MARK: - Private
    /// The fresh notes one link away, each as often as a pair reaches it.
    private func step(
        _ db: StoreTransaction,
        from frontier: Set<String>,
        kind: LinkKind?,
        at now: Int
    ) throws -> [ExpandedNote] {
        let reached = try LinkReader(plasticity: plasticity)
            .pairs(db, kind: kind, touching: Array(frontier), siblingDiscount: siblingDiscount, at: now)
            .filter { pair in pair.weight >= plasticity.neighborFloor }
            .map { pair in (id: frontier.contains(pair.first) ? pair.second : pair.first, pair: pair) }
        let headers = try FetchFreshNoteHeadersOperation(noteIds: Array(Set(reached.map(\.id))))
            .execute(db)
            .reduce(into: [String: MetaRow]()) { headers, header in headers[header.id] = header }
        
        return reached.compactMap { id, pair in
            headers[id].map { header in
                ExpandedNote(
                    id: id,
                    title: header.title,
                    summary: header.summary,
                    weight: pair.weight,
                    rankWeight: pair.rankWeight
                )
            }
        }
    }
}
