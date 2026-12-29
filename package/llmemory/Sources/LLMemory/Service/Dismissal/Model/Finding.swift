//
//  Finding.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// A question about whether a note, or the corpus, should be changed.
struct Finding: Hashable, Sendable {
    // MARK: - Property
    let kind: FindingKind
    /// Which one of the kind it is, where one subject may have several. A candidate is the only one of its kind.
    let fingerprint: FindingFingerprint
    
    /// The changes any one of which would answer it.
    var requestedChanges: Set<RequestedChange> {
        switch kind {
        case .split:
            return [.divide]
        
        case .costly, .warning(code: "note-oversized"):
            return [.divide, .shorten]
        
        case .warning:
            return [.mend(self)]
        }
    }
    
    // MARK: - Initializer
    init(kind: FindingKind, fingerprint: FindingFingerprint = FindingFingerprint(rawValue: "")) {
        self.kind = kind
        self.fingerprint = fingerprint
    }
    
    // MARK: - Public
    // MARK: - Private
}
