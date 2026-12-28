//
//  Table.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import Foundation

public struct Table: Equatable, Sendable {
    // MARK: - Property
    /// The statement that created the table, without the differences in spelling that do not change its meaning.
    public let definition: String
    public let columns: Set<String>
    public let indexes: Set<String>
    public let triggers: Set<String>
    
    // MARK: - Initializer
    init(_ database: Database, name: String) throws {
        definition = Self.normalized(
            try String.fetchOne(
                database,
                sql: "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
                arguments: [name]
            ) ?? ""
        )
        columns = Set(try String.fetchAll(
            database,
            sql: "SELECT name FROM pragma_table_info(?)",
            arguments: [name]
        ))
        indexes = try Self.names(database, of: "index", on: name)
        triggers = try Self.names(database, of: "trigger", on: name)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func names(_ database: Database, of type: String, on table: String) throws -> Set<String> {
        Set(try String.fetchAll(
            database,
            sql: """
                SELECT name FROM sqlite_master
                WHERE type = ? AND tbl_name = ? AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\'
                """,
            arguments: [type, table]
        ))
    }
    
    private static func normalized(_ sql: String) -> String {
        sql.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in line.range(of: "--").map { comment in line[..<comment.lowerBound] } ?? line }
            .joined(separator: " ")
            .lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s*([(),])\s*"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "\"", with: "")
            .trimmingCharacters(in: .whitespaces)
    }
}
