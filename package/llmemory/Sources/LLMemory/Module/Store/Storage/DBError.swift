//
//  DBError.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import SQLiteKit

enum DBError: Error, CustomStringConvertible {
    case databaseMissing(path: String)
    case directoryMissing(path: String)
    /// The database has migrations left to take.
    case migrationPending
    /// The database has taken migrations this build does not know.
    case migrationSuperseded
    /// The migrations ran, and the tables still are not the ones they describe.
    case schemaMismatch([SchemaDifference])
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .databaseMissing(path):
            return "no database at \(path)"
        
        case let .directoryMissing(path):
            return "no directory at \(path)"
        
        case .migrationPending:
            return "the database has pending migrations"
        
        case .migrationSuperseded:
            return "the database was migrated past the last known migration"
        
        case let .schemaMismatch(differences):
            return "the database schema differs from the migrated one:\n"
                + differences.map(\.description).joined(separator: "\n")
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
