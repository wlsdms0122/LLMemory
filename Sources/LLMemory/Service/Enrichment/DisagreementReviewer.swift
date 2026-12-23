//
//  DisagreementReviewer.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Holds the association edges a model proposed against the note vectors, and keeps a review flag on the notes of every
/// edge the vectors do not support.
struct DisagreementReviewer: Sendable {
    // MARK: - Property
    static let flagKind = "enrich_review"
    
    /// The cosine below which an edge and the vectors disagree.
    private let floor: Double
    private let vectorMath = VectorMath()
    
    // MARK: - Initializer
    init(floor: Double) {
        self.floor = floor
    }
    
    // MARK: - Public
    /// Flags what disagrees and resolves the flags whose disagreement is gone. Without vectors nothing can be measured,
    /// so the flags stay as they are.
    @discardableResult
    func review(_ db: StoreTransaction, now: Int) throws -> EnrichmentReviewPass {
        var pass = EnrichmentReviewPass()
        let vectors = try FetchNoteVectorsOperation().execute(db)
        
        guard !vectors.isEmpty else { return pass }
        
        var flagged = Set<String>()
        
        for link in try FetchLinksOperation(kind: .assoc).execute(db) {
            guard let similarity = similarity(of: link, in: vectors), similarity < floor else { continue }
            
            for noteId in [link.src, link.dst] {
                try AddRippleFlagOperation(
                    noteId: noteId,
                    kind: Self.flagKind,
                    reason: "assoc edge \(link.src)↔\(link.dst) cosine \(String(format: "%.3f", similarity)) "
                        + "< floor \(String(format: "%.2f", floor))",
                    now: now
                )
                    .execute(db)
                
                flagged.insert(noteId)
            }
        }
        
        pass.flagged = flagged.count
        
        for noteId in try FetchFlaggedNoteIdsOperation(flag: Self.flagKind).execute(db)
        where !flagged.contains(noteId) {
            pass.resolved += try ResolveRippleFlagOperation(
                noteId: noteId,
                kind: Self.flagKind,
                reason: "disagreement cleared (cosine recovered or edge pruned)",
                now: now
            )
                .execute(db)
        }
        
        return pass
    }
    
    /// How many association edges each producer proposed, and how many of them the vectors disagree with.
    func provenanceStats(_ db: StoreTransaction) throws -> [EnrichmentStatus.ProvenanceStat] {
        let links = try FetchLinksOperation(kind: .assoc).execute(db)
        
        guard !links.isEmpty else { return [] }
        
        let vectors = try FetchNoteVectorsOperation().execute(db)
        
        return Dictionary(grouping: links) { link in link.provenance ?? "(none)" }
            .sorted { lhs, rhs in lhs.key < rhs.key }
            .map { provenance, links in
                EnrichmentStatus.ProvenanceStat(
                    provenance: provenance,
                    assocEdges: links.count,
                    disagreeEdges: links.count { link in
                        similarity(of: link, in: vectors).map { value in value < floor } ?? false
                    }
                )
            }
    }
    
    // MARK: - Private
    private func similarity(of link: LinkRow, in vectors: [String: [Float]]) -> Double? {
        guard let source = vectors[link.src], let destination = vectors[link.dst] else { return nil }
        
        return vectorMath.cosine(source, destination)
    }
}
