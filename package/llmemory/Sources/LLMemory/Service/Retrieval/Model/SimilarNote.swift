//
//  SimilarNote.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct SimilarNote: Sendable {
    // MARK: - Property
    public let id: String
    public let title: String
    public let summary: String?
    public let tags: [String]
    public let section: String?
    
    // MARK: - Initializer
    init(_ row: SearchRow) {
        id = row.id
        title = row.title
        summary = row.summary
        tags = row.tags
        section = row.section
    }
    
    // MARK: - Public
    // MARK: - Private
}
