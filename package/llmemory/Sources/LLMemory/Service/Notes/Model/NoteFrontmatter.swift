//
//  NoteFrontmatter.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct NoteFrontmatter: Encodable, Sendable {
    // MARK: - Property
    private let document: FrontmatterDocument
    
    // MARK: - Initializer
    init(_ document: FrontmatterDocument) {
        self.document = document
    }
    
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        try document.encode(to: encoder)
    }
    
    // MARK: - Private
}
