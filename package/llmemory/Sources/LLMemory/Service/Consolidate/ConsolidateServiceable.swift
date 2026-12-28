//
//  ConsolidateServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Periodic tidying: a non-destructive `integrate`, plus candidate and report surfaces that show what tidying would
/// find. The kind lists are instance members so a caller holding only this protocol can read them. That way `--kind` is
/// validated against the same service that consumes it.
protocol ConsolidateServiceable: Sendable {
    var candidateRetrievalKinds: [String] { get }
    var candidateStructuralKinds: [String] { get }
    var candidateValidKinds: [String] { get }
    
    func candidates(
        kinds: [String],
        limit: Int
    ) async throws -> [String: CandidateBatch]
    
    func integrate() async throws -> IntegrateResult
    
    func report() async throws -> ConsolidateTagReport
}
