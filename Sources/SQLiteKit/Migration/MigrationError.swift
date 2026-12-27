//
//  MigrationError.swift
//  SQLiteKit
//
//  Created by JSilver on 12/25/26.
//

public enum MigrationError: Error, Equatable, CustomStringConvertible {
    /// The database has taken steps this history does not know, so nothing here can tell what its tables mean.
    case superseded(version: Int, latest: Int)
    
    // MARK: - Property
    public var description: String {
        switch self {
        case let .superseded(version, latest):
            return "the database is at version \(version), past \(latest), the last one known"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
