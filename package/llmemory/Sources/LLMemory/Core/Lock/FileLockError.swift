//
//  FileLockError.swift
//  LLMemory
//
//  Created by JSilver on 8/18/26.
//

import Foundation

enum FileLockError: Error, CustomStringConvertible {
    case failed(errno: Int32)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .failed(errorNumber):
            // The path is left out on purpose: a lock file is not a thing the
            // caller asked for, and the one who chose where it goes is the one
            // reporting this.
            return "file lock failed: errno=\(errorNumber)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
