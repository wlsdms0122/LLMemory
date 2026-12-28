//
//  Schema.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// The tables a database has, as far as two databases can be compared by them.
public struct Schema: Equatable, Sendable {
    // MARK: - Property
    public let tables: [String: Table]
    
    // MARK: - Initializer
    /// Reads the schema of an open database. The tables SQLite keeps for itself, a virtual table's storage among
    /// them, are left out.
    public init(_ database: Database) throws {
        let names = try String.fetchAll(database, sql: """
            SELECT name FROM pragma_table_list
            WHERE schema = 'main' AND type IN ('table', 'virtual') AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\'
            """)
        
        tables = try names.reduce(into: [:]) { tables, name in tables[name] = try Table(database, name: name) }
    }
    
    // MARK: - Public
    /// What would have to change here to arrive at `expected`, ordered by kind and then by name.
    public func differences(from expected: Schema) -> [SchemaDifference] {
        let shared = expected.tables.keys.filter { name in tables[name] != nil }.sorted()
        let missing = expected.tables.keys.filter { name in tables[name] == nil }.sorted()
        let unexpected = tables.keys.filter { name in expected.tables[name] == nil }.sorted()
        
        return shared.filter { name in tables[name]?.definition != expected.tables[name]?.definition }
            .map(SchemaDifference.definitionMismatch)
            + missing.map(SchemaDifference.tableMissing)
            + unexpected.map(SchemaDifference.tableUnexpected)
            + shared.flatMap { name -> [SchemaDifference] in
                guard let actual = tables[name], let wanted = expected.tables[name] else { return [] }
                
                return wanted.columns.subtracting(actual.columns).sorted()
                    .map { column in .columnMissing(table: name, column: column) }
                    + actual.columns.subtracting(wanted.columns).sorted()
                    .map { column in .columnUnexpected(table: name, column: column) }
                    + wanted.indexes.subtracting(actual.indexes).sorted()
                    .map { index in .indexMissing(table: name, index: index) }
                    + actual.indexes.subtracting(wanted.indexes).sorted()
                    .map { index in .indexUnexpected(table: name, index: index) }
                    + wanted.triggers.subtracting(actual.triggers).sorted()
                    .map { trigger in .triggerMissing(table: name, trigger: trigger) }
                    + actual.triggers.subtracting(wanted.triggers).sorted()
                    .map { trigger in .triggerUnexpected(table: name, trigger: trigger) }
            }
    }
    
    // MARK: - Private
}
