//
//  DismissalVerdict.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

struct DismissalVerdict: Sendable {
    // MARK: - Property
    let isOffered: Bool
    /// The latest first.
    let dismissals: [PastDismissal]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
