//
//  CatalogNote.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Model types are top-level. A name that could mean something else in this module takes a domain prefix, and a name
/// that is clear on its own stays bare.
struct CatalogNote: Sendable {
    // MARK: - Property
    let id: String
    let title: String
    let summary: String?
    let priority: String
    let hitCount: Int
    let createdAt: Int
    let editedAt: Int
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
