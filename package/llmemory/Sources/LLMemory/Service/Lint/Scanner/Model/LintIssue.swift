//
//  LintIssue.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// `key` identifies a finding within its code and target, and keep-decisions are recorded against it. A nil `key` falls
/// back to `code`, so a rule that reports several findings of one code on one note must give each its own `key`.
public struct LintIssue: Encodable, Sendable {
    public enum CodingKeys: String, CodingKey {
        case severity, code, message, subject, dismissals
        case targetScope = "target_scope"
    }
    
    // MARK: - Property
    public let severity: String
    public let code: String
    public let message: String
    public let target: LintTarget
    /// The past dismissals that declined what this asks for.
    public private(set) var dismissals: [PastDismissal] = []
    let key: String?
    
    var finding: Finding {
        Finding(kind: .warning(code: code), fingerprint: FindingFingerprint(of: key ?? code))
    }
    
    // MARK: - Initializer
    public init(
        _ severity: String,
        _ code: String,
        _ message: String,
        _ target: LintTarget,
        key: String? = nil
    ) {
        self.severity = severity
        self.code = code
        self.message = message
        self.target = target
        self.key = key
    }
    
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(severity, forKey: .severity)
        try container.encode(code, forKey: .code)
        try container.encode(message, forKey: .message)
        try container.encode(target.db, forKey: .targetScope)
        try container.encode(target.subject, forKey: .subject)
        
        if !dismissals.isEmpty { try container.encode(dismissals, forKey: .dismissals) }
    }
    
    func with(dismissals: [PastDismissal]) -> LintIssue {
        var issue = self
        issue.dismissals = dismissals
        
        return issue
    }
    
    // MARK: - Private
}
