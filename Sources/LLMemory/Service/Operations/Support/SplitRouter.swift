//
//  SplitRouter.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Lists what a split cannot place by itself, so the author has to route it to a child.
struct SplitRouter: Sendable {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func artifacts(_ db: StoreTransaction, of noteId: String) throws -> [RouteArtifact] {
        let (outbound, inbound) = try FetchLinkFanOperation(fromId: noteId).execute(db)
        let links = (outbound + inbound)
            .filter { edge in LinkKind(rawValue: edge.kind).map(SplitPolicy.init)?.isRouted ?? false }
            .map { edge in RouteArtifact(type: "link", kind: edge.kind, neighbor: edge.other, term: nil) }
        let terms = try FetchRetrievalTermsOperation(status: .active, noteIds: [noteId]).execute(db)
            .map { term in RouteArtifact(type: "term", kind: nil, neighbor: nil, term: term.term) }
        
        return links + terms
    }
    
    // MARK: - Private
}
