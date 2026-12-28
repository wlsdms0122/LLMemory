//
//  ConnectionTests.swift
//  SQLiteKitTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import SQLiteKit
import Testing

@Suite("Connection Tests")
struct ConnectionTests {
    // MARK: - Property
    private let sut: Connection
    
    // MARK: - Initializer
    init() throws {
        sut = try Connection()
        
        try sut.write { database in
            try database.execute(sql: """
                CREATE TABLE parent (id INTEGER PRIMARY KEY, name TEXT);
                CREATE TABLE child (parent_id INTEGER NOT NULL REFERENCES parent(id)); -- trailing comment
                """)
        }
    }
    
    // MARK: - Test
    @Test("a write that throws leaves nothing behind")
    func writeRollsBackWhole() throws {
        // Given
        
        // When
        #expect(throws: DatabaseError.self) {
            try sut.write { database in
                try database.execute(sql: "INSERT INTO parent (name) VALUES ('a')")
                try database.execute(sql: "INSERT INTO nowhere VALUES (1)")
            }
        }
        
        // Then
        #expect(try count("parent") == 0)
    }
    
    @Test("a write inside a read is refused, and the next write is not")
    func readRefusesWrites() throws {
        // Given
        
        // When
        let error = #expect(throws: DatabaseError.self) {
            try sut.read { database in try database.execute(sql: "INSERT INTO parent (name) VALUES ('a')") }
        }
        
        // Then
        #expect(error?.primaryCode == 8)
        try sut.write { database in try database.execute(sql: "INSERT INTO parent (name) VALUES ('b')") }
        #expect(try count("parent") == 1)
    }
    
    @Test("a failed savepoint rolls back alone and hands back its error")
    func savepointRollsBackAlone() throws {
        // Given
        
        // When
        let outcome = try sut.write { database in
            try database.execute(sql: "INSERT INTO parent (name) VALUES ('kept')")
            
            return try database.savepoint {
                try database.execute(sql: "INSERT INTO parent (name) VALUES ('dropped')")
                _ = try database.savepoint { try database.execute(sql: "INSERT INTO parent (name) VALUES ('inner')") }
                try database.execute(sql: "INSERT INTO nowhere VALUES (1)")
            }
        }
        
        // Then
        #expect(throws: DatabaseError.self) { try outcome.get() }
        #expect(try sut.read { database in try String.fetchAll(database, sql: "SELECT name FROM parent") } == ["kept"])
    }
    
    @Test("every storage class survives the round trip, and an empty value is not NULL")
    func valuesRoundTrip() throws {
        // Given
        let arguments: Arguments = [7, 0.5, "", "é\u{0}ß", Data(), Data([0, 255]), nil, true]
        
        // When
        let row = try #require(try sut.read { database in
            try Row.fetchOne(
                database,
                sql: "SELECT ? AS i, ? AS r, ? AS e, ? AS t, ? AS z, ? AS b, ? AS n, ? AS f",
                arguments: arguments
            )
        })
        
        // Then
        #expect(row["i"] as Int == 7)
        #expect(row["r"] as Double == 0.5)
        #expect(row["e"] as String? == "")
        #expect(row["t"] as String == "é\u{0}ß")
        #expect(row["z"] as Data? == Data())
        #expect(row["b"] as Data == Data([0, 255]))
        #expect(row["n"] as String? == nil)
        #expect(row["f"] as Bool)
    }
    
    @Test("a statement with too few or too many arguments does not run", arguments: [[1], [1, 2, 3]])
    func argumentCountIsChecked(values: [Int]) {
        // Given
        
        // When
        
        // Then
        #expect(throws: DatabaseError.self) {
            try sut.read { database in
                try Row.fetchAll(database, sql: "SELECT ?, ?", arguments: Arguments(values))
            }
        }
    }
    
    @Test("a migration that leaves a foreign key dangling does not commit")
    func migrationChecksForeignKeys() throws {
        // Given
        
        // When
        #expect(throws: DatabaseError.self) {
            try sut.migrate { database in try database.execute(sql: "INSERT INTO child VALUES (42)") }
        }
        
        // Then
        #expect(try count("child") == 0)
        #expect(throws: DatabaseError.self) {
            try sut.write { database in try database.execute(sql: "INSERT INTO child VALUES (42)") }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private func count(_ table: String) throws -> Int {
        try sut.read { database in try Int.fetchOne(database, sql: "SELECT COUNT(*) FROM \(table)") } ?? 0
    }
}
