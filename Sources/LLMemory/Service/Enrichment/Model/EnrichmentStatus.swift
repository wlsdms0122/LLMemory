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
        public let associationEdges: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    public let termCounts: [(kind: String, status: String, count: Int)]
    public let associationTotal: Int
    public let associationActive: Int
    public let associationDormant: Int
    public let provenanceStats: [ProvenanceStat]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
