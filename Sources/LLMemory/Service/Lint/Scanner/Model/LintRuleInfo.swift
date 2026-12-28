//
//  LintRuleInfo.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// A lint rule's entry in the rule catalog. `db` names what the rule needs to read in order to report anything.
public struct LintRuleInfo: Encodable {
    // MARK: - Property
    public let code: String
    public let severity: String
    public let db: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
