//
//  BrainLayoutError.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

enum BrainLayoutError: Error, CustomStringConvertible {
    case notUnderBrainRoot(String)
    case notALiveNote(path: String, reason: String)
    case unreadableFolder(path: String, reason: String)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .notUnderBrainRoot(path):
            return "file not under BRAIN_ROOT: \(path)"
        
        case let .notALiveNote(path, reason):
            return "not a live note: \(path) (\(reason))"
        
        case let .unreadableFolder(path, reason):
            return "cannot look into \(path), so nothing was done: \(reason)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
