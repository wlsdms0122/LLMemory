//
//  SplitRouter.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Lists what a split cannot place by itself, so the author has to route it to a child.
struct SplitRouter: Sendable {
    // MARK: - Property
    let links: LinkReader
    
    // MARK: - Initializer
    // MARK: - Public
    func artifacts(_ db: StoreTransaction, of noteId: String, at now: Int) throws -> [RouteArtifact] {
        let links = try links.links(db, touching: [noteId], at: now)
            .map(\.link)
            .filter { link in LinkKind(rawValue: link.kind).map(SplitPolicy.init)?.isRouted ?? false }
            .map { link in
                RouteArtifact(
                    type: "link",
                    kind: link.kind,
                    neighbor: link.source == noteId ? link.destination : link.source,
                    term: nil
                )
            }
        let terms = try FetchRetrievalTermsOperation(status: .active, noteIds: [noteId]).execute(db)
            .map { term in RouteArtifact(type: "term", kind: nil, neighbor: nil, term: term.term) }
        
        return links + terms
    }
    
    // MARK: - Private
}
