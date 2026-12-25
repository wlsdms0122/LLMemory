//
//  SplitPolicy.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// What a split does with something the split note owned.
enum SplitPolicy: Sendable {
    case rebuild
    case drop
    case route
    case routeRevalidate
    case autoRedistribute
    case autoCopy
    
    // MARK: - Property
    /// The policy of every table that cascades from a note. `note_links` is not here: its rows go by link kind.
    static let byTable: [String: SplitPolicy] = [
        "tags": .rebuild,
        "note_extra": .rebuild,
        "note_actions": .rebuild,
        "note_ref_markers": .rebuild,
        "note_entities": .rebuild,
        "note_entries": .rebuild,
        "note_source": .rebuild,
        "note_vectors": .rebuild,
        "note_retrieval_terms": .routeRevalidate,
        "ripple_flags": .drop,
        "note_usage": .drop,
        "note_reading_costs": .autoRedistribute,
        "candidate_dismissals": .drop,
        "note_lifecycle_events": .drop
    ]
    
    /// Whether the author of the split has to say which child it goes to.
    var isRouted: Bool { self == .route || self == .routeRevalidate }
    
    // MARK: - Initializer
    init(_ kind: LinkKind) {
        self = switch kind {
        case .assoc: .route
        case .mergeAncestor, .supersedes, .promotedTo: .drop
        case .cooccur: .autoRedistribute
        case .reference: .rebuild
        case .sibling: .autoCopy
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
