//
//  LinkWriter.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Every change to a link's strength. A change reaches the links to notes that are away as it does any other.
struct LinkWriter: Sendable {
    // MARK: - Property
    let plasticity: LinkPlasticity
    
    private var reader: LinkReader { LinkReader(plasticity: plasticity) }
    
    // MARK: - Initializer
    // MARK: - Public
    /// Adds evidence to a learned link, making the link if there is none and the evidence is enough to be kept.
    func reinforce(
        _ db: StoreTransaction,
        _ link: LinkRow?,
        source: String,
        destination: String,
        kind: LinkKind,
        by gain: Double,
        at time: Int,
        provenance: String? = nil
    ) throws {
        guard let (first, second) = kind.endpoints(source: source, destination: destination) else { return }
        
        let sum = plasticity.sum(link?.strength ?? 0, at: link?.strengthenedAt ?? time, gaining: gain, at: time)
        guard sum.strength > 0 else { return }
        
        try UpsertLinkOperation(
            LinkRow(
                source: first,
                destination: second,
                kind: kind.rawValue,
                strength: sum.strength,
                strengthenedAt: sum.time,
                createdAt: link?.createdAt ?? time,
                provenance: link?.provenance ?? provenance
            )
        )
            .execute(db)
    }
    
    /// Proposes that two notes belong together. Proposing again renews the proposal and adds nothing to it.
    func propose(
        _ db: StoreTransaction,
        source: String,
        destination: String,
        confidence: Double,
        provenance: String?,
        at now: Int
    ) throws -> Double {
        guard let (first, second) = LinkKind.association.endpoints(source: source, destination: destination) else { return 0 }
        
        let current = try reader.links(db, kind: .association, touching: [first], at: now)
            .first { weighed in weighed.link.source == first && weighed.link.destination == second }
        let strength = max(current?.strength ?? 0, plasticity.proposalStrength(confidence: confidence))
        
        // A forgotten proposal is gone, so a new one is made in its own name.
        if current == nil {
            try DeleteLinkOperation(source: first, destination: second, kind: LinkKind.association.rawValue).execute(db)
        }
        
        try UpsertLinkOperation(
            LinkRow(
                source: first,
                destination: second,
                kind: LinkKind.association.rawValue,
                strength: strength,
                strengthenedAt: now,
                createdAt: now,
                provenance: provenance
            )
        )
            .execute(db)
        
        return plasticity.weight(ofStrength: strength)
    }
    
    /// Gives a note's links to the note it was merged into. Links its text makes are left to whoever indexes the text.
    func redirect(_ db: StoreTransaction, from noteId: String, into targetId: String, at now: Int) throws {
        for weighed in try reader.links(db, touching: [noteId], includingAway: true, at: now)
        where !NoteArtifactPolicy.reconstructableLinkKinds.contains(weighed.link.kind) {
            let link = weighed.link
            
            try give(
                db,
                weighed,
                share: 1,
                source: link.source == noteId ? targetId : link.source,
                destination: link.destination == noteId ? targetId : link.destination,
                at: now
            )
        }
        try DeleteNoteLinksOperation(noteId: noteId).execute(db)
    }
    
    /// Writes a link between other notes with a share of this one's strength. What an asserted link says is not divided,
    /// and two proposals become the stronger of them, as when one is made again.
    func give(
        _ db: StoreTransaction,
        _ weighed: WeighedLink,
        share: Double,
        source: String,
        destination: String,
        at now: Int
    ) throws {
        let link = weighed.link
        let kind = LinkKind(rawValue: link.kind)
        guard source != destination else { return }
        
        let (first, second) = kind?.endpoints(source: source, destination: destination) ?? (source, destination)
        
        guard let kind, let strength = weighed.strength else {
            return try AddLinkOperation(
                LinkRow(
                    source: first,
                    destination: second,
                    kind: link.kind,
                    strength: weighed.strength.map { strength in strength * share },
                    strengthenedAt: weighed.strength.map { _ in now },
                    createdAt: link.createdAt,
                    provenance: link.provenance
                )
            )
                .execute(db)
        }
        
        let current = try FetchLinksOperation(kind: kind, noteIds: [first], includesAway: true).execute(db)
            .first { row in row.source == first && row.destination == second }
        
        if kind == .association, let current, let time = current.strengthenedAt,
            plasticity.remaining(of: current.strength ?? 0, after: now - time) >= strength * share {
            return
        }
        if kind == .association {
            try DeleteLinkOperation(source: first, destination: second, kind: kind.rawValue).execute(db)
        }
        
        try reinforce(
            db,
            kind == .association ? nil : current,
            source: first,
            destination: second,
            kind: kind,
            by: strength * share,
            at: now,
            provenance: link.provenance
        )
    }
    
    /// Works every learned strength out at `now` and stores it as set then, so that what has passed keeps the half-life
    /// and the forget floor it passed under when they are about to change.
    func settle(_ db: StoreTransaction, at now: Int) throws {
        _ = try removeForgotten(db, at: now)
        
        for link in try FetchLinksOperation(includesAway: true).execute(db) {
            guard let strength = link.strength, let time = link.strengthenedAt, time < now else { continue }
            
            try UpsertLinkOperation(
                LinkRow(
                    source: link.source,
                    destination: link.destination,
                    kind: link.kind,
                    strength: plasticity.remaining(of: strength, after: now - time),
                    strengthenedAt: now,
                    createdAt: link.createdAt,
                    provenance: link.provenance
                )
            )
                .execute(db)
        }
    }
    
    /// Removes what is stored of the links forgotten at `now`. No evidence dated before it may still come.
    func removeForgotten(_ db: StoreTransaction, at now: Int) throws -> Int {
        let forgotten = try FetchLinksOperation(includesAway: true).execute(db).filter { link in
            guard let strength = link.strength, let strengthenedAt = link.strengthenedAt else { return false }
            
            return plasticity.remaining(of: strength, after: now - strengthenedAt) == 0
        }
        
        for link in forgotten {
            try DeleteLinkOperation(source: link.source, destination: link.destination, kind: link.kind).execute(db)
        }
        
        return forgotten.count
    }
    
    // MARK: - Private
}
