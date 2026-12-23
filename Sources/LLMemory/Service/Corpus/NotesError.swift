//
//  NotesError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

enum NotesError: Error, CustomStringConvertible {
    case notUnderBrainRoot(String)
    case notALiveNote(path: String, reason: String)
    case unreadableFolder(path: String, reason: String)
    case unknownIds([String])
    case invalidAction(String)
    case trashUnreadable(nid: String, files: [String], matched: Bool)
    
    var description: String {
        switch self {
        case .notUnderBrainRoot(let path):
            return "file not under BRAIN_ROOT: \(path)"
        
        case .notALiveNote(let path, let reason):
            return "not a live note: \(path) — \(reason)"
        
        case let .unreadableFolder(path, reason):
            return "cannot look into \(path), so the notes were not read and nothing changed: \(reason)"
        
        case .unknownIds(let ids):
            return "unknown id: \(ids.joined(separator: ", "))"
        
        case .invalidAction(let action):
            return "invalid action name: '\(action)' (a letter a-z, then letters, digits and _)"
        
        case .trashUnreadable(let nid, let files, let matched):
            let why = matched
                ? "a readable incarnation of '\(nid)' was found, but an unreadable trash file may be a "
                    + "later one — restoring the readable one would quietly bring back an older version"
                : "one of them may be '\(nid)' itself, so 'not in trash' would be a guess"
            
            return "cannot resolve '\(nid)' in trash — \(files.count) trash file(s) unreadable; "
                + why + ": \(files.joined(separator: "; "))"
        }
    }
}
