//
//  EnrichmentStatus.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct EnrichmentStatus: Sendable {
    public struct ProvenanceStat: Sendable {
        // MARK: - Property
        public let provenance: String
        public let assocEdges: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    public let termCounts: [(kind: String, status: String, count: Int)]
    public let assocTotal: Int
    public let assocActive: Int
    public let assocDormant: Int
    public let provenanceStats: [ProvenanceStat]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
