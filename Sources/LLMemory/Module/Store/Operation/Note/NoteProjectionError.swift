//
//  NoteProjectionError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

enum NoteProjectionError: Error, CustomStringConvertible {
    case invalidPriority(String)
    case stampedFileVanished(nid: String, path: String)
    
    var description: String {
        switch self {
        case let .invalidPriority(priority):
            return "invalid priority: \(priority)"
        
        case let .stampedFileVanished(nid, path):
            return "note file vanished between write and stamp: \(nid) → \(path)"
        }
    }
}
