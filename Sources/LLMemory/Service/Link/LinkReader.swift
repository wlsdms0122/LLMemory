//
//  LinkReader.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Links as they weigh at a time. A forgotten link is not among them, and one to a note that is away only when asked
/// for.
struct LinkReader: Sendable {
    private struct Pair: Hashable {
        // MARK: - Property
        let first: String
        let second: String
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    let plasticity: LinkPlasticity
    
    // MARK: - Initializer
    // MARK: - Public
    func links(
        _ db: StoreTransaction,
        kind: LinkKind? = nil,
        touching noteIds: [String]? = nil,
        includingAway: Bool = false,
        at now: Int
    ) throws -> [WeighedLink] {
        try FetchLinksOperation(kind: kind, noteIds: noteIds, includesAway: includingAway).execute(db)
            .compactMap { link in weigh(link, at: now) }
    }
    
    func pairs(
        _ db: StoreTransaction,
        kind: LinkKind? = nil,
        touching noteIds: [String]? = nil,
        siblingDiscount: Double = 1,
        at now: Int
    ) throws -> [PairWeight] {
        let links = try links(db, kind: kind, touching: noteIds, at: now)
        
        return Dictionary(grouping: links) { weighed in
            Pair(
                first: min(weighed.link.source, weighed.link.destination),
                second: max(weighed.link.source, weighed.link.destination)
            )
        }
            .map { pair, links in
                let asserted = links.filter { weighed in weighed.strength == nil }
                let learned = plasticity.weight(ofStrength: links.compactMap(\.strength).reduce(0, +))
                let said = asserted
                    .map { weighed in weighed.link.kind == LinkKind.sibling.rawValue ? siblingDiscount : 1 }
                    .max() ?? 0
                
                return PairWeight(
                    first: pair.first,
                    second: pair.second,
                    weight: asserted.isEmpty ? learned : 1,
                    rankWeight: max(said, learned)
                )
            }
    }
    
    // MARK: - Private
    private func weigh(_ link: LinkRow, at now: Int) -> WeighedLink? {
        guard let strength = link.strength, let strengthenedAt = link.strengthenedAt else {
            return WeighedLink(link: link, strength: nil, weight: 1)
        }
        
        let remaining = plasticity.remaining(of: strength, after: now - strengthenedAt)
        guard remaining > 0 else { return nil }
        
        return WeighedLink(link: link, strength: remaining, weight: plasticity.weight(ofStrength: remaining))
    }
}
