//
//  LintDismissalKind.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The dismissal kind of a lint finding, stored as `lint:<code>` or `lint:<code>#<fingerprint>`.
struct LintDismissalKind: RawRepresentable, Hashable, Sendable {
    // MARK: - Property
    static let prefix = "lint:"
    
    let code: String
    /// Which of the code's findings was dismissed. Without one the dismissal covers the whole code.
    let fingerprint: String?
    
    var rawValue: String {
        guard let fingerprint else { return Self.prefix + code }
        
        return "\(Self.prefix)\(code)#\(fingerprint)"
    }
    
    // MARK: - Initializer
    init?(rawValue: String) {
        guard rawValue.hasPrefix(Self.prefix) else { return nil }
        
        let body = rawValue.dropFirst(Self.prefix.count)
        
        guard let separator = body.firstIndex(of: "#") else {
            code = String(body)
            fingerprint = nil
            return
        }
        
        code = String(body[..<separator])
        fingerprint = String(body[body.index(after: separator)...])
    }
    
    init(code: String) {
        self.code = code
        fingerprint = nil
    }
    
    init(code: String, finding key: String) {
        self.code = code
        fingerprint = Self.digest(key)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// FNV-1a. The digest is stored, so it has to stay the same across processes and releases.
    private static func digest(_ text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x1000_0000_01b3
        }
        
        return String(hash, radix: 36)
    }
}
