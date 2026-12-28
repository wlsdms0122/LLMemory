//
//  NoteFamily.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The notes a split produced, plus the gist that indexes them when one exists. A finding is reported against `key`,
/// the gist if there is one and the first member otherwise, so a family is one finding however many members it has.
struct NoteFamily {
    // MARK: - Property
    let stem: String?
    let members: [String]
    let hasIndex: Bool
    let key: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
