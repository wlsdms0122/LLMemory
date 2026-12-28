//
//  Row.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import SQLite3

/// One result row, copied out of the statement that produced it.
public struct Row: Sendable {
    // MARK: - Property
    private let columns: [String]
    private let values: [Value]
    
    // MARK: - Initializer
    init(columns: [String], values: [Value]) {
        self.columns = columns
        self.values = values
    }
    
    // MARK: - Public
    public static func fetchAll(_ database: Database, sql: String, arguments: Arguments = []) throws -> [Row] {
        try database.fetch(sql: sql, arguments: arguments)
    }
    
    public static func fetchOne(_ database: Database, sql: String, arguments: Arguments = []) throws -> Row? {
        try database.fetch(sql: sql, arguments: arguments, limit: 1).first
    }
    
    /// The row of a query that always has one, such as an aggregate without a `GROUP BY`.
    public static func fetchExisting(_ database: Database, sql: String, arguments: Arguments = []) throws -> Row {
        guard let row = try fetchOne(database, sql: sql, arguments: arguments) else {
            throw DatabaseError(code: SQLITE_NOTFOUND, message: "no row", sql: sql)
        }
        
        return row
    }
    
    /// Nil is SQL's NULL. A column the query did not select, or one holding another type, is a mistake in the
    /// query and stops here.
    public subscript<T: ValueConvertible>(_ column: String) -> T? {
        guard let index = columns.firstIndex(of: column) else {
            preconditionFailure("no column '\(column)' in \(columns)")
        }
        
        return decode(T.self, at: index)
    }
    
    public subscript<T: ValueConvertible>(_ column: String) -> T {
        guard let value: T = self[column] else {
            preconditionFailure("column '\(column)' is NULL")
        }
        
        return value
    }
    
    func first<T: ValueConvertible>(as type: T.Type) -> T? {
        decode(type, at: 0)
    }
    
    // MARK: - Private
    private func decode<T: ValueConvertible>(_ type: T.Type, at index: Int) -> T? {
        if case .null = values[index] { return nil }
        
        guard let value = T(values[index]) else {
            preconditionFailure("column '\(columns[index])' is not a \(type): \(values[index])")
        }
        
        return value
    }
}
