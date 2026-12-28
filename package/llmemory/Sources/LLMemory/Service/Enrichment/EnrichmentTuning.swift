//
//  EnrichmentTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// Tuning values for the enrichment passes, resolved from one brain's genes.
struct EnrichmentTuning: Sendable {
    // MARK: - Property
    /// How deep the round-trip search looks for the note a term claims.
    let roundtripTopK: Int
    
    /// Document frequency above which a term is too common to be a cue.
    let idfDFCeiling: Double
    
    // MARK: - Initializer
    init(_ genes: Genes) {
        roundtripTopK = genes.int("enrich.roundtrip_topk")
        idfDFCeiling = genes.double("enrich.idf_df_ceiling")
    }
    
    // MARK: - Public
    // MARK: - Private
}
