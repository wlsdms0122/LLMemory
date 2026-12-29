//
//  NoteFamily.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The notes a split produced, and the note that leads to them when there is one.
struct NoteFamily {
    // MARK: - Property
    let stem: String?
    let members: [String]
    /// The note named by the stem, or else one that cites every member. It may be a member.
    let index: String?
    
    /// The note a finding is reported against, so that a family is one finding however many members it has.
    var key: String { index ?? members.first ?? "" }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
