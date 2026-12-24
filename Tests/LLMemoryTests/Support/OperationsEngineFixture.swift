//
//  OperationsEngineFixture.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLite
@testable import LLMemory

/// Takes operations the way the command does, as JSON, in a transaction of its own.
extension OperationsEngine {
    static func apply(_ storage: SQLiteStorage, _ brain: BrainContext, _ payload: [String: Any]) -> OperationsResult {
        do {
            let engine = engine(of: brain)
            let decoded = try decode(payload, with: engine)
            
            return try StoreConnection(try storage.connect()).write { db in
                let result = engine.apply(db, decoded)
                
                try brain.loadCommitted(db)
                
                return result
            }
        } catch {
            return OperationsResult(
                status: "failed",
                opResults: [],
                error: "\(error)",
                rejectedIndex: nil,
                rationale: "",
                recoveryFailed: []
            )
        }
    }
    
    static func dryRun(_ storage: SQLiteStorage, _ brain: BrainContext, _ payload: [String: Any]) -> OperationsDryRunResult {
        do {
            let engine = engine(of: brain)
            let decoded = try decode(payload, with: engine)
            
            return try StoreConnection(try storage.connect()).read { db in engine.dryRun(db, decoded) }
        } catch {
            return OperationsDryRunResult(status: "failed", opCount: nil, error: "\(error)", rejectedIndex: nil)
        }
    }
    
    // MARK: - Private
    private static func engine(of brain: BrainContext) -> OperationsEngine {
        OperationsEngine(
            lint: LintScanner(rules: LintRuleRegistry(), brain: brain),
            keywords: FrequencyKeywordExtractor(),
            brain: brain
        )
    }
    
    private static func decode(_ payload: [String: Any], with engine: OperationsEngine) throws -> [String: Any] {
        let json = String(decoding: try JSONSerialization.data(withJSONObject: payload), as: UTF8.self)
        
        guard let decoded = engine.decodePayload(json) else { throw TestFailure("not a payload: \(json)") }
        
        return decoded
    }
}
