//
//  NoteSourceInput.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Checks and normalizes the `source` field. Both methods go through `decodeSource`, so the input that is refused and
/// the input that is normalized follow the same rule.
struct NoteSourceInput {
    // MARK: - Property
    private let frontmatter = Frontmatter()
    
    // MARK: - Initializer
    // MARK: - Public
    func finalizeSource(_ items: Any?) throws -> [String] {
        guard let items else { return [] }
        
        return try frontmatter.decodeSource(items)
    }
    
    func sourceInputError(_ items: Any?) -> String? {
        guard let items else { return nil }
        
        do {
            _ = try frontmatter.decodeSource(items)
            
            return nil
        } catch {
            return "\(error)"
        }
    }
    
    // MARK: - Private
}
