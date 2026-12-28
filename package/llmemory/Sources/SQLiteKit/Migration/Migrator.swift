//
//  Migrator.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// Moves a database along a history of migrations. How far it has come is the version of the last step taken, kept
/// in the file's `user_version`.
public struct Migrator: Sendable {
    // MARK: - Property
    private let migrations: [any Migration]
    
    private var latest: Int {
        migrations.last?.version ?? 0
    }
    
    // MARK: - Initializer
    public init(_ migrations: [any Migration]) {
        self.migrations = migrations.sorted { lhs, rhs in lhs.version < rhs.version }
    }
    
    // MARK: - Public
    public func status(_ database: Database) throws -> MigrationStatus {
        let version = try version(database)
        
        if version < latest { return .pending }
        if version > latest { return .superseded }
        
        return .current
    }
    
    /// Takes every step the database has not taken, and hands the result to `validate` before anything is
    /// committed. When either throws, the database stays where it was. One that has gone past this history is refused.
    public func migrate(
        _ connection: Connection,
        validate: (Database) throws -> Void = { _ in }
    ) throws {
        try connection.migrate { database in
            let version = try version(database)
            
            guard version <= latest else { throw MigrationError.superseded(version: version, latest: latest) }
            
            for migration in migrations where migration.version > version {
                try migration.migrate(database)
                // A pragma takes no placeholder.
                try database.execute(sql: "PRAGMA user_version = \(migration.version)")
            }
            
            try validate(database)
        }
    }
    
    /// The schema a database has once it has taken every step.
    public func schema() throws -> Schema {
        let connection = try Connection()
        try migrate(connection)
        
        return try connection.read { database in try Schema(database) }
    }
    
    // MARK: - Private
    private func version(_ database: Database) throws -> Int {
        try Int.fetchOne(database, sql: "PRAGMA user_version") ?? 0
    }
}
