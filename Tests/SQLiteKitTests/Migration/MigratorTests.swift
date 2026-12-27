//
//  MigratorTests.swift
//  SQLiteKitTests
//
//  Created by JSilver on 12/23/26.
//

@testable import SQLiteKit
import Testing

@Suite("Migrator Tests")
struct MigratorTests {
    private struct Step: Migration {
        // MARK: - Property
        let version: Int
        let sql: String
        
        // MARK: - Initializer
        // MARK: - Public
        func migrate(_ database: Database) throws {
            try database.execute(sql: sql)
        }
        
        // MARK: - Private
    }
    
    private struct Refused: Error { }
    
    // MARK: - Property
    private let first = Step(version: 1, sql: "CREATE TABLE item (id INTEGER PRIMARY KEY)")
    private let second = Step(version: 2, sql: "ALTER TABLE item ADD COLUMN name TEXT")
    private let connection: Connection
    
    // MARK: - Initializer
    init() throws {
        connection = try Connection()
    }
    
    // MARK: - Test
    @Test("only the steps the database has not taken run, in order of version")
    func migrateTakesRemainingSteps() throws {
        // Given
        try Migrator([first]).migrate(connection)
        
        let sut = Migrator([second, first])
        
        #expect(try connection.read(sut.status) == .pending)
        
        // When
        try sut.migrate(connection)
        
        // Then
        #expect(try connection.read(sut.status) == .current)
        #expect(try connection.read { database in try Schema(database) } == sut.schema())
    }
    
    @Test("a database that has taken more steps than the history knows is superseded")
    func statusReportsSuperseded() throws {
        // Given
        try Migrator([first, second]).migrate(connection)
        
        let sut = Migrator([first])
        
        // When
        
        // Then
        #expect(try connection.read(sut.status) == .superseded)
    }
    
    @Test("a database past the history is not migrated, though its tables are the same")
    func migrateRefusesSuperseded() throws {
        // Given
        try Migrator([first, Step(version: 2, sql: "INSERT INTO item (id) VALUES (1)")]).migrate(connection)
        
        let sut = Migrator([first])
        
        // When
        
        // Then
        #expect(throws: MigrationError.superseded(version: 2, latest: 1)) { try sut.migrate(connection) }
    }
    
    @Test("a refused result leaves the database at the step it was on")
    func migrateRollsBackWhenRefused() throws {
        // Given
        let sut = Migrator([first])
        
        // When
        #expect(throws: Refused.self) {
            try sut.migrate(connection) { _ in throw Refused() }
        }
        
        // Then
        #expect(try connection.read(sut.status) == .pending)
        #expect(try connection.read { database in try Schema(database) }.tables.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
}
