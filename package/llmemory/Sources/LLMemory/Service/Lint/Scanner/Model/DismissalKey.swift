//
//  DismissalKey.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

struct DismissalKey: Hashable, Sendable {
    // MARK: - Property
    let target: LintTarget
    let kind: LintDismissalKind
    let finding: FindingFingerprint
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
