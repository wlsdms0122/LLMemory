//
//  LintOutput.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// A finding with the identity of the rule that produced it attached. The engine returns this.
struct LintOutput {
    // MARK: - Property
    let severity: LintSeverity
    let code: String
    let message: String
    let target: LintTarget
    let key: String?
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
