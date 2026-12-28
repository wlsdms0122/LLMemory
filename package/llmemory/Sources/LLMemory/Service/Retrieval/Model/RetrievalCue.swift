//
//  RetrievalCue.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The number of cues taken from a free-text input. The search box and the associative snapshot ask the same question
/// of the same kind of input, so both use this limit. A term validator looks at a single term and sets its own number.
public enum RetrievalCue {
    public static let limit = 15
}
