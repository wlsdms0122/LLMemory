//
//  EnrichmentTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// What the enrichment passes are tuned by, resolved from one brain's config.
///
/// The keys and their defaults live here and nowhere else. The passes
/// take these numbers as parameters, so without one owner the same default
/// would be spelled at each call site that passes it down, and drift the first
/// time one is tuned.
struct EnrichmentTuning: Sendable {
    // MARK: - Property
    /// How deep the round-trip search looks for the note a term claims.
    let roundtripTopK: Int
    
    /// Document frequency above which a term is too common to be a cue.
    let idfDFCeiling: Double
    
    // MARK: - Initializer
    init(_ config: Config) {
        roundtripTopK = config.getInt("enrich.roundtrip_topk", default: 10)
        idfDFCeiling = config.getDouble("enrich.idf_df_ceiling", default: 0.25)
    }
    
    // MARK: - Public
    // MARK: - Private
}
