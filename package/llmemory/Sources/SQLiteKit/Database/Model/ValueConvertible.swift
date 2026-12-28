//
//  ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// A type SQLite can hold in one column.
public protocol ValueConvertible {
    var databaseValue: Value { get }
    
    /// Nil when the stored value is not one of this type's.
    init?(_ value: Value)
}

public extension ValueConvertible {
    /// The first column of every row. A NULL has no value to give and stops here.
    static func fetchAll(_ database: Database, sql: String, arguments: Arguments = []) throws -> [Self] {
        try database.fetch(sql: sql, arguments: arguments)
            .map { row in
                guard let value = row.first(as: Self.self) else {
                    preconditionFailure("NULL where \(Self.self) was asked for: \(sql)")
                }
                
                return value
            }
    }
    
    /// The first column of the first row. Nil when there is no row, or when the value is NULL.
    static func fetchOne(_ database: Database, sql: String, arguments: Arguments = []) throws -> Self? {
        try database.fetch(sql: sql, arguments: arguments, limit: 1)
            .first?
            .first(as: Self.self)
    }
}
