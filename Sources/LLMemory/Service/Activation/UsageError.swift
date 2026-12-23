//
//  UsageError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

enum UsageError: Error, CustomStringConvertible {
    case notSurfaced(String)
    
    var description: String {
        switch self {
        case let .notSurfaced(id):
            return "note '\(id)' was not surfaced in any recent activity window — cannot mark unobserved usage"
        }
    }
}
