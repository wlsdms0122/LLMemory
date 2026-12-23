//
//  TermVerdict.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

enum TermVerdict: Sendable {
    case active
    case pending
    case rejected(TermRejection)
}
