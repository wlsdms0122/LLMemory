//
//  AtomicFileWriterError.swift
//  LLMemory
//
//  Created by JSilver on 12/27/26.
//

import Foundation

enum AtomicFileWriterError: Error, CustomStringConvertible {
    case failed(path: String, errno: Int32)
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .failed(path, errorNumber):
            "cannot write \(path): \(String(cString: strerror(errorNumber)))"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
