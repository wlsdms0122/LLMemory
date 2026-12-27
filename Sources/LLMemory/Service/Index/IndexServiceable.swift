//
//  IndexServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Catalog maintenance. Brings the DB up to what the cortex says and checks its integrity.
protocol IndexServiceable: Sendable {
    func build(rebuild: Bool) async throws -> Indexer.BuildResult
    
    func reindex(filePaths: [String]) async throws -> [Indexer.ReindexOutcome]
    
    func check(level: IntegrityLevel) async throws -> (ok: Bool, msgs: [String])
    
    func verifySources() async throws -> SourceVerifyResult
    
    func validateTerms(rejectStale: Bool) async throws -> ValidateTermsResult
}
