//
//  OperationsEngineFixture.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/9/26.
//

import Foundation
import SQLite
@testable import LLMemory

// Fixture adapter over the production entry — the payload is serialized to the
// JSON string the CLI would send, decoded through the service's single decode
// door, and applied through the engine's transaction body. It opens the
// transaction and takes no wider fence: a fixture owns its brain, and the
// store's exclusive scope is what the CLI suite covers.
extension OperationsEngine {
    static func apply(
        _ storage: SQLiteStorage,
        _ brain: BrainContext,
        _ payload: [String: Any],
        sessionId: SessionId? = nil
    ) -> OperationsResult {
        do {
            let json = try Self.encodePayload(payload)
            let engine = OperationsEngine(
                lint: LintScanner(rules: LintRuleRegistry(), brain: brain),
                keywords: FrequencyKeywordExtractor(),
                brain: brain
            )

            guard let decoded = engine.decodePayload(json) else {
                return OperationsResult(
                    status: "rejected",
                    opResults: [],
                    error: "payload must be a JSON object",
                    rejectedIndex: nil,
                    rationale: "",
                    recoveryFailed: []
                )
            }

            return try StoreConnection(try storage.connect()).write { db in
                let result = engine.apply(db, decoded, sessionId: sessionId)

                try brain.loadCommitted(db)

                return result
            }
        } catch {
            return OperationsResult(
                status: "failed",
                opResults: [],
                error: "\(error)",
                rejectedIndex: nil,
                rationale: payload["rationale"] as? String ?? "",
                recoveryFailed: []
            )
        }
    }

    static func dryRun(
        _ storage: SQLiteStorage,
        _ brain: BrainContext,
        _ payload: [String: Any]
    ) -> OperationsDryRunResult {
        do {
            let json = try Self.encodePayload(payload)
            let engine = OperationsEngine(
                lint: LintScanner(rules: LintRuleRegistry(), brain: brain),
                keywords: FrequencyKeywordExtractor(),
                brain: brain
            )

            guard let decoded = engine.decodePayload(json) else {
                return OperationsDryRunResult(
                    status: "rejected",
                    opCount: nil,
                    error: "payload must be a JSON object",
                    rejectedIndex: nil
                )
            }

            return try StoreConnection(try storage.connect()).read { db in
                engine.dryRun(db, decoded)
            }
        } catch {
            return OperationsDryRunResult(
                status: "rejected",
                opCount: nil,
                error: "\(error)",
                rejectedIndex: nil
            )
        }
    }

    private static func encodePayload(_ payload: [String: Any]) throws -> String {
        struct EncodeFailure: Error, CustomStringConvertible {
            var description: String { "fixture encode failed: payload is not UTF-8 JSON" }
        }

        let data = try JSONSerialization.data(withJSONObject: payload)

        guard let text = String(data: data, encoding: .utf8) else { throw EncodeFailure() }

        return text
    }
}
