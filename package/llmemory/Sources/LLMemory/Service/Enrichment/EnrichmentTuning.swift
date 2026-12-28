//
//  EnrichmentTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// Tuning values for the enrichment passes, resolved from one brain's config. Keep their keys and defaults only here.
/// The passes take these numbers as parameters, so a default repeated at a call site would drift when one is tuned.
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
