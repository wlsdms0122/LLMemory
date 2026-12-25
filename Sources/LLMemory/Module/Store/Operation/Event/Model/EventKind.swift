//
//  EventKind.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

/// What an event row records.
enum EventKind: String, Sendable {
    case capture
    case consolidation
    case reminder
}
