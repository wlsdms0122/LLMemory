//
//  SplitPolicy.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// What a split does with a link of the note that was split, by the kind of the link.
enum SplitPolicy: Sendable {
    case rebuild
    case drop
    case route
    case autoRedistribute
    case autoCopy
    
    // MARK: - Property
    /// Whether the author of the split has to say which child it goes to.
    var isRouted: Bool { self == .route }
    
    // MARK: - Initializer
    init(_ kind: LinkKind) {
        self = switch kind {
        case .association: .route
        case .mergeAncestor, .supersedes, .promotedTo: .drop
        case .cooccur: .autoRedistribute
        case .reference: .rebuild
        case .sibling: .autoCopy
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
