//
//  TrashError.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

enum TrashError: Error, CustomStringConvertible {
    case unreadable(nid: String, files: [String], matched: Bool)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .unreadable(nid, files, matched):
            let why = matched
                ? "a readable incarnation of '\(nid)' was found, but an unreadable trash file may be a "
                    + "later one, so restoring the readable one would quietly bring back an older version"
                : "one of them may be '\(nid)' itself, so 'not in trash' would be a guess"
            
            return "cannot resolve '\(nid)' in trash: \(files.count) trash file(s) unreadable; "
                + why + ": \(files.joined(separator: "; "))"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
