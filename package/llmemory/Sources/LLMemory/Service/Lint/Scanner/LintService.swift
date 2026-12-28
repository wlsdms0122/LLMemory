//
//  LintService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Runs lint scans inside a read scope. The scanner decides what counts as a defect.
public struct LintService: LintServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    let scanner: any LintScanning
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext, scanner: any LintScanning) {
        self.storage = storage
        self.brain = brain
        self.scanner = scanner
    }
    
    // MARK: - Public
    public func lint(
        id: String?,
        code: String?,
        severity: String?,
        limit: Int?,
        includeDismissed: Bool
    ) async throws -> [LintIssue] {
        try await storage.read { db in
            try scanner.scan(
                db,
                id: id,
                code: code,
                severity: severity,
                limit: limit,
                includeDismissed: includeDismissed
            )
        }
    }
    
    public func ruleCatalog() -> [LintRuleInfo] {
        scanner.ruleCatalog()
    }
    
    // MARK: - Private
}
