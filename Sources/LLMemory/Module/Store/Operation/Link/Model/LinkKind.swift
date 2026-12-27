//
//  LinkKind.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// What an edge between two notes means. The raw value is what `note_links.kind` stores, so writers and readers must
/// use the same spelling. Keep the classifications below as switches without `default`, so a new kind does not compile
/// until each one classifies it.
public enum LinkKind: String, CaseIterable, Sendable {
    // MARK: - Property
    case cooccur
    case reference
    case mergeAncestor = "merge_ancestor"
    case supersedes
    case promotedTo = "promoted_to"
    case sibling
    case association = "assoc"
    
    /// Whether the edge says the same thing read from either end. An
    /// undirected pair is stored with its endpoints ordered, so the same
    /// relation cannot arrive twice wearing opposite directions.
    var isUndirected: Bool {
        switch self {
        case .cooccur, .association, .sibling: true
        case .reference, .mergeAncestor, .supersedes, .promotedTo: false
        }
    }
    
    /// Whether the system formed this edge by observation rather than being told. Decay and pruning apply to learned
    /// edges, because a relation nobody asserted may fade.
    var isLearned: Bool {
        switch self {
        case .cooccur, .association: true
        case .reference, .mergeAncestor, .supersedes, .promotedTo, .sibling: false
        }
    }
    
    /// Whether the edge records where a note came from. Lineage is asserted by
    /// an operation, carries full weight, and is exempt from decay.
    var isLineage: Bool {
        switch self {
        case .promotedTo, .supersedes, .mergeAncestor: true
        case .cooccur, .association, .sibling, .reference: false
        }
    }
    
    /// Whether an inbound edge of this kind refuses a delete. Deliberate edges
    /// block because deleting the target would silently break something a
    /// person or an operation asserted; learned edges do not, because they
    /// describe the graph rather than depend on it.
    var blocksDelete: Bool {
        switch self {
        case .reference, .promotedTo, .supersedes, .mergeAncestor, .sibling: true
        case .cooccur, .association: false
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// The stored spellings of the matching kinds, for binding to an `IN (…)` list. They are derived from the
    /// classification so that the list and the classification cannot disagree.
    static func rawValues(where matches: (LinkKind) -> Bool) -> [String] {
        allCases.filter(matches).map { kind in kind.rawValue }
    }
    
    /// The stored form of an edge: nothing links to itself, and an undirected
    /// pair is ordered so that (a, b) and (b, a) are one row rather than two.
    func endpoints(source: String, destination: String) -> (source: String, destination: String)? {
        guard source != destination else { return nil }
        
        if isUndirected, source > destination { return (destination, source) }
        
        return (source, destination)
    }
    
    // MARK: - Private
}
