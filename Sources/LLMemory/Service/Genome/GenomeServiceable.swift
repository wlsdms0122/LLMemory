//
//  GenomeServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Reads the plasticity parameters, their mutation history, and offline reranking under a candidate value. Gene values
/// are written through `GenomeWriter`, so that each change belongs to the caller's unit of work.
protocol GenomeServiceable: Sendable {
    func list() async throws -> [GeneListRow]
    
    func history(
        gene: String?,
        limit: Int
    ) async throws -> [GeneHistoryRow]
    
    func shadow(
        gene: String,
        value: Double,
        limit: Int,
        sampleDiffs: Int
    ) async throws -> GenomeShadowResult
}
