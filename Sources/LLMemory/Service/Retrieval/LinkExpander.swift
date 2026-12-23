//
//  LinkExpander.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Walks the link graph outward from a set of notes and keeps the strongest link each note was reached by.
struct LinkExpander: Sendable {
    // MARK: - Property
    let minWeight: Double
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
        var reached: [String: ExpandedNote] = [:]
        var visited = Set(noteIds)
        var frontier = visited
        
        for _ in 0..<hops where !frontier.isEmpty {
            let notes = try FetchLinkedNotesOperation(
                noteIds: Array(frontier),
                kind: kind,
                minWeight: minWeight,
                siblingDiscount: siblingDiscount
            )
                .execute(db)
                .filter { note in !visited.contains(note.id) }
            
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
}
