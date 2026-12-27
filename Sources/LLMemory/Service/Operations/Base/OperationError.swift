//
//  OperationError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Thrown when an op's write finds something that validation did not catch or that has changed since. A case carries
/// only values and `description` writes the sentence, so every throw site words the same failure the same way.
enum OperationError: Error, CustomStringConvertible {
    /// A note the op is about has no file, though the catalog says it exists.
    case noteFileMissing(op: String, id: String)
    /// A restore target is not in cortex/.trash/.
    case notInTrash(String)
    /// A lint finding a keep-decision was about is no longer being reported.
    case findingVanished(code: String, subject: String)
    /// A `position` that passed validation but that the write cannot read. It is carried as text because it is only
    /// reported back, and an `Any` payload would cost the type its Sendable.
    case unreadablePosition(String)
    
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    var description: String {
        switch self {
        case let .noteFileMissing(op, id):
            return "\(op): note file missing: \(id)"
        
        case let .notInTrash(id):
            return "not in trash: \(id)"
        
        case let .findingVanished(code, subject):
            return "dismiss_candidate: '\(code)' finding on \(subject) is no longer present"
        
        case let .unreadablePosition(position):
            return "position must be 'end'/'start' or {after|before: <path>}, got: \(position)"
        }
    }
    
    // MARK: - Private
}
