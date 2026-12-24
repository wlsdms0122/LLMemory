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
        src: String,
        dst: String,
        kind: LinkKind,
        by gain: Double,
        at time: Int,
        provenance: String? = nil
    ) throws {
        guard let (source, destination) = kind.endpoints(src: src, dst: dst) else { return }
        
        let sum = plasticity.sum(link?.strength ?? 0, at: link?.strengthenedAt ?? time, gaining: gain, at: time)
        guard sum.strength > 0 else { return }
        
        try UpsertLinkOperation(
            LinkRow(
                src: source,
                dst: destination,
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
        src: String,
        dst: String,
        confidence: Double,
        provenance: String?,
        at now: Int
    ) throws -> Double {
        guard let (source, destination) = LinkKind.assoc.endpoints(src: src, dst: dst) else { return 0 }
        
        let current = try reader.links(db, kind: .assoc, touching: [source], at: now)
            .first { weighed in weighed.link.src == source && weighed.link.dst == destination }
        let strength = max(current?.strength ?? 0, plasticity.proposalStrength(confidence: confidence))
        
        // A forgotten proposal is gone, so a new one is made in its own name.
        if current == nil {
            try DeleteLinkOperation(src: source, dst: destination, kind: LinkKind.assoc.rawValue).execute(db)
        }
        
        try UpsertLinkOperation(
            LinkRow(
                src: source,
                dst: destination,
                kind: LinkKind.assoc.rawValue,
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
                src: link.src == noteId ? targetId : link.src,
                dst: link.dst == noteId ? targetId : link.dst,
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
        src: String,
        dst: String,
        at now: Int
    ) throws {
        let link = weighed.link
        let kind = LinkKind(rawValue: link.kind)
        guard src != dst else { return }
        
        let (source, destination) = kind?.endpoints(src: src, dst: dst) ?? (src, dst)
        
        guard let kind, let strength = weighed.strength else {
            return try AddLinkOperation(
                LinkRow(
                    src: source,
                    dst: destination,
                    kind: link.kind,
                    strength: weighed.strength.map { strength in strength * share },
                    strengthenedAt: weighed.strength.map { _ in now },
                    createdAt: link.createdAt,
                    provenance: link.provenance
                )
            )
                .execute(db)
        }
        
        let current = try FetchLinksOperation(kind: kind, noteIds: [source], includesAway: true).execute(db)
            .first { row in row.src == source && row.dst == destination }
        
        if kind == .assoc, let current, let time = current.strengthenedAt,
            plasticity.remaining(of: current.strength ?? 0, after: now - time) >= strength * share {
            return
        }
        if kind == .assoc {
            try DeleteLinkOperation(src: source, dst: destination, kind: kind.rawValue).execute(db)
        }
        
        try reinforce(
            db,
            kind == .assoc ? nil : current,
            src: source,
            dst: destination,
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
                    src: link.src,
                    dst: link.dst,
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
            try DeleteLinkOperation(src: link.src, dst: link.dst, kind: link.kind).execute(db)
        }
        
        return forgotten.count
    }
    
    // MARK: - Private
}
