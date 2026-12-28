//
//  FindingFingerprint.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

import Foundation

/// Tells one finding of a lint code from the others on the same target.
struct FindingFingerprint: RawRepresentable, Hashable, Sendable {
    // MARK: - Property
    let rawValue: String
    
    // MARK: - Initializer
    init(rawValue: String) {
        self.rawValue = rawValue
    }
    
    /// FNV-1a. It is stored, so it has to stay the same across processes and releases.
    init(of key: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x1000_0000_01b3
        }
        
        rawValue = String(hash, radix: 36)
    }
    
    // MARK: - Public
    // MARK: - Private
}
