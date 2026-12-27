//
//  SectionError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

enum SectionError: Error, CustomStringConvertible {
    case parse(String)
    case notFound(String)
    case ambiguous(String)
    case guarded(String)
    case invariant([SectionEdit.PathCollision], noteId: String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .parse(message), let .notFound(message), let .ambiguous(message),
            let .guarded(message):
            return message
        
        case let .invariant(collisions, noteId):
            let details = collisions.map { collision in collision.display() }
                .joined(separator: "; ")
            let prefix = noteId.isEmpty ? "" : "note \(noteId): "
            
            return "\(prefix)section path collision: \(details)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
