//
//  DatabaseError.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import SQLite3

public struct DatabaseError: Error, Equatable, CustomStringConvertible {
    // MARK: - Property
    /// The extended result code. Its low byte is the primary one.
    public let code: Int32
    public let message: String
    public let sql: String?
    
    public var primaryCode: Int32 {
        code & 0xFF
    }
    
    public var description: String {
        let failure = "SQLite error \(primaryCode): \(message)"
        
        return sql.map { sql in "\(failure) - while executing `\(sql)`" } ?? failure
    }
    
    // MARK: - Initializer
    init(code: Int32, message: String, sql: String? = nil) {
        self.code = code
        self.message = message
        self.sql = sql
    }
    
    // MARK: - Public
    // MARK: - Private
}
