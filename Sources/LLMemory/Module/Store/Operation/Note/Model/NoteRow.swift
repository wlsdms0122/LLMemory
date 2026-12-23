//
//  NoteRow.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

struct NoteRow: Sendable {
    // MARK: - Property
    let id: String
    let title: String
    let summary: String
    let priority: String
    let stale: Bool
    let template: String?
    let locked: Bool
    let seed: Bool
    let editedAt: Int
    let wordCount: Int
    let sectionCount: Int
    let contentHash: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
