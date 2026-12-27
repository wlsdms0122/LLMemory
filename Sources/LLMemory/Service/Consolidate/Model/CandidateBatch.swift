//
//  CandidateBatch.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public enum CandidateBatch: Sendable {
    case split([SplitCandidate])
    case costly([CostlyCandidate])
    case flagged([FlaggedCandidate])
    case clusters([CandidateCluster])
    case missingEdge([MissingEdge])
    case nearDuplicate([NearDuplicate])
    
    // MARK: - Property
    public var count: Int {
        switch self {
        case let .split(items):
            return items.count
        
        case let .costly(items):
            return items.count
        
        case let .flagged(items):
            return items.count
        
        case let .clusters(items):
            return items.count
        
        case let .missingEdge(items):
            return items.count
        
        case let .nearDuplicate(items):
            return items.count
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
