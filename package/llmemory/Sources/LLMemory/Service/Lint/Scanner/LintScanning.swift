//
//  LintScanning.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Runs the lint rules inside a scope the caller has opened, and owns no storage. Findings a person has dismissed are
/// left out unless `includeDismissed` is set. It is separate from `LintServiceable` so that a caller which only scans
/// does not depend on a database handle.
protocol LintScanning: Sendable {
    var dismissibleCodes: Set<String> { get }
    var errorCodes: Set<String> { get }
    
    func ruleCatalog() -> [LintRuleInfo]
    
    func scan(
        _ db: StoreTransaction,
        id: String?,
        code: String?,
        severity: String?,
        limit: Int?,
        includeDismissed: Bool
    ) throws -> [LintIssue]
}
