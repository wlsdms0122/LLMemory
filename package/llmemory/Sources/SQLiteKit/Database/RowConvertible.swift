//
//  RowConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// A value one result row describes. Conforming a model says how its columns are named once, and queries hand back
/// the model.
public protocol RowConvertible {
    init(row: Row)
}

public extension RowConvertible {
    static func fetchAll(_ database: Database, sql: String, arguments: Arguments = []) throws -> [Self] {
        try Row.fetchAll(database, sql: sql, arguments: arguments).map(Self.init(row:))
    }
    
    static func fetchOne(_ database: Database, sql: String, arguments: Arguments = []) throws -> Self? {
        try Row.fetchOne(database, sql: sql, arguments: arguments).map(Self.init(row:))
    }
}
