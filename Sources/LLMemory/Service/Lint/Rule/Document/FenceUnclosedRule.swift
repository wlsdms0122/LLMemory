//
//  FenceUnclosedRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct FenceUnclosedRule: LintDocumentRule {
    // MARK: - Property
    let code = "fence-unclosed"
    let severity = LintSeverity.error
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ document: LintDocument) -> [LintFinding] {
        guard let openLine = document.unclosedFence else { return [] }
        
        return [
            .init("unclosed code fence (opened at line \(openLine + 1)), so the rest of the body is treated as fenced")
        ]
    }
    
    // MARK: - Private
}
