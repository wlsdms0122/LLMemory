//
//  SchemaMigrator.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLite

/// Moves a database through the migration catalogue. How far it has come is the id of the last migration applied,
/// kept in the file's `user_version`.
struct SchemaMigrator {
    // MARK: - Property
    private let migrations: [any StoreMigration]
    
    private var latest: Int {
        migrations.last?.id ?? 0
    }
    
    // MARK: - Initializer
    init(_ migrations: [any StoreMigration]) {
        self.migrations = migrations.sorted { lhs, rhs in lhs.id < rhs.id }
    }
    
    // MARK: - Public
    func isPending(_ db: Database) throws -> Bool {
        try version(db) < latest
    }
    
    /// Whether a binary that knows more migrations than this one has been here.
    func isSuperseded(_ db: Database) throws -> Bool {
        try version(db) > latest
    }
    
    func migrate(_ db: Database) throws {
        let version = try version(db)
        
        for migration in migrations where migration.id > version {
            try migration.migrate(db)
            // A pragma takes no placeholder.
            try db.execute(sql: "PRAGMA user_version = \(migration.id)")
        }
    }
    
    // MARK: - Private
    private func version(_ db: Database) throws -> Int {
        try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
    }
}
