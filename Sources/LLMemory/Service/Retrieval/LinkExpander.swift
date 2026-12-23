//
//  LinkExpander.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Walks the link graph outward from a list of notes. Nearer notes come first, and among equals the one that more of
/// the notes before it lead to.
struct LinkExpander: Sendable {
    // MARK: - Property
    private struct Arrival {
        // MARK: - Property
        let place: Int
        let activation: Double
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    let plasticity: LinkPlasticity
    let siblingDiscount: Double
    
    // MARK: - Initializer
    // MARK: - Public
    /// `noteIds` are in the order they matter, which decides between notes that are otherwise equal.
    func expand(
        _ db: StoreTransaction,
        from noteIds: [String],
        hops: Int = 1,
        limit: Int = 10,
        kind: LinkKind? = nil,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> [ExpandedNote] {
        var visited = Set<String>()
        var sources = noteIds
            .filter { id in visited.insert(id).inserted }
            .map { id in (id: id, activation: 1.0) }
        var reached: [ExpandedNote] = []
        
        for _ in 0..<hops where !sources.isEmpty && reached.count < limit {
            let notes = try step(db, from: sources, avoiding: visited, kind: kind, at: now)
            
            reached += notes
            visited.formUnion(notes.map(\.id))
            sources = notes.map { note in (id: note.id, activation: note.activation) }
        }
        
        return Array(reached.prefix(limit))
    }
    
    // MARK: - Private
    /// The fresh notes one link farther than `sources`, in order.
    private func step(
        _ db: StoreTransaction,
        from sources: [(id: String, activation: Double)],
        avoiding visited: Set<String>,
        kind: LinkKind?,
        at now: Int
    ) throws -> [ExpandedNote] {
        let places = Dictionary(uniqueKeysWithValues: sources.enumerated().map { place, source in (source.id, place) })
        let pairs = try LinkReader(plasticity: plasticity)
            .pairs(db, kind: kind, touching: sources.map(\.id), siblingDiscount: siblingDiscount, at: now)
            .filter { pair in pair.weight >= plasticity.neighborFloor }
        var arrivals: [String: [Arrival]] = [:]
        
        for pair in pairs {
            for id in [pair.first, pair.second] where !visited.contains(id) {
                guard let place = places[pair.other(than: id)] else { continue }
                
                arrivals[id, default: []].append(
                    Arrival(place: place, activation: sources[place].activation * pair.rankWeight)
                )
            }
        }
        
        return try FetchFreshNoteHeadersOperation(noteIds: Array(arrivals.keys)).execute(db)
            .map { header in
                let arrivals = arrivals[header.id] ?? []
                
                return (
                    note: ExpandedNote(
                        id: header.id,
                        title: header.title,
                        summary: header.summary,
                        activation: total(arrivals.map(\.activation))
                    ),
                    place: arrivals.map(\.place).min() ?? 0
                )
            }
            .sorted { lhs, rhs in
                if lhs.note.activation != rhs.note.activation { return lhs.note.activation > rhs.note.activation }
                if lhs.place != rhs.place { return lhs.place < rhs.place }
                
                return lhs.note.id < rhs.note.id
            }
            .map(\.note)
    }
    
    /// Added from the greatest, so that equal terms give equal sums whatever order they were found in.
    private func total(_ terms: [Double]) -> Double {
        terms.sorted(by: >).reduce(0, +)
    }
}
