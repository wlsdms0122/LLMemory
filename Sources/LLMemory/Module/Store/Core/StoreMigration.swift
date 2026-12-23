//
//  StoreMigration.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLite

public protocol StoreMigration: Sendable {
    var id: Int { get }
    var description: String? { get }

    func migrate(_ db: Database) throws
}

public extension StoreMigration {
    var description: String? { nil }
}
