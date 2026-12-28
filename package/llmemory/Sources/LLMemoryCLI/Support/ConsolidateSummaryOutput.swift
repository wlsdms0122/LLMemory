//
//  ConsolidateSummaryOutput.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Shared reporting for consolidate passes. It renders the summary as a reflected result, plain or JSON, so that each
/// pass does not decide its own report format.
struct ConsolidateSummaryOutput {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func emit<T: Encodable>(_ summary: T, json: Bool) {
        CommandOutput().renderReflected(summary, json: json)
    }
    
    // MARK: - Private
}
