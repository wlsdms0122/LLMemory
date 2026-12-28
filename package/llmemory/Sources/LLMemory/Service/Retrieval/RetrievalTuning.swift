//
//  RetrievalTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// Retrieval tuning values, resolved from one brain's genes. Operations take these numbers instead of deriving them
/// mid-query. That lets a genome shadow replay swap one gene and state which values it ran with.
struct RetrievalTuning: Sendable {
    // MARK: - Property
    /// How many FTS hits seed an associative snapshot.
    let similarLimit: Int
    
    /// How many link hops the snapshot expands through.
    let expandHops: Int
    
    let plasticity: LinkPlasticity
    
    /// How much a sibling link is discounted against a deliberate one.
    let siblingDiscount: Double
    
    // MARK: - Initializer
    init(
        similarLimit: Int,
        expandHops: Int,
        plasticity: LinkPlasticity,
        siblingDiscount: Double
    ) {
        self.similarLimit = similarLimit
        self.expandHops = expandHops
        self.plasticity = plasticity
        self.siblingDiscount = siblingDiscount
    }
    
    // MARK: - Public
    // MARK: - Private
}
