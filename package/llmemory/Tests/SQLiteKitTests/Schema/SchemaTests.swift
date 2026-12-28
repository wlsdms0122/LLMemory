//
//  SchemaTests.swift
//  SQLiteKitTests
//
//  Created by JSilver on 12/23/26.
//

@testable import SQLiteKit
import Testing

@Suite("Schema Tests")
struct SchemaTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("spelling, comments and a virtual table's storage are not part of a schema")
    func schemaIgnoresSpelling() throws {
        // Given
        let sut = try schema("""
            CREATE TABLE item (id INTEGER PRIMARY KEY, name TEXT);
            CREATE VIRTUAL TABLE item_fts USING fts5(name);
            """)
        let respelled = try schema("""
            CREATE TABLE "item" (
              id   INTEGER PRIMARY KEY, -- the row
              name TEXT
            );
            CREATE VIRTUAL TABLE item_fts USING fts5(name);
            """)
        
        // When
        
        // Then
        #expect(sut == respelled)
        #expect(sut.tables.keys.sorted() == ["item", "item_fts"])
    }
    
    @Test("every kind of difference is named by what differs")
    func differencesNameWhatDiffers() throws {
        // Given
        let expected = try schema("""
            CREATE TABLE item (id INTEGER PRIMARY KEY, name TEXT);
            CREATE INDEX idx_item_name ON item(name);
            CREATE TRIGGER item_added AFTER INSERT ON item BEGIN SELECT 1; END;
            CREATE TABLE gone (id INTEGER);
            CREATE TABLE checked (id INTEGER CHECK (id > 0));
            """)
        let sut = try schema("""
            CREATE TABLE item (id INTEGER PRIMARY KEY, label TEXT);
            CREATE INDEX idx_item_label ON item(label);
            CREATE TRIGGER item_changed AFTER UPDATE ON item BEGIN SELECT 1; END;
            CREATE TABLE extra (id INTEGER);
            CREATE TABLE checked (id INTEGER);
            """)
        
        // When
        let differences = sut.differences(from: expected)
        
        // Then
        #expect(differences == [
            .definitionMismatch(table: "checked"),
            .definitionMismatch(table: "item"),
            .tableMissing("gone"),
            .tableUnexpected("extra"),
            .columnMissing(table: "item", column: "name"),
            .columnUnexpected(table: "item", column: "label"),
            .indexMissing(table: "item", index: "idx_item_name"),
            .indexUnexpected(table: "item", index: "idx_item_label"),
            .triggerMissing(table: "item", trigger: "item_added"),
            .triggerUnexpected(table: "item", trigger: "item_changed")
        ])
        #expect(expected.differences(from: expected).isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func schema(_ sql: String) throws -> Schema {
        let connection = try Connection()
        
        return try connection.write { database in
            try database.execute(sql: sql)
            
            return try Schema(database)
        }
    }
}
