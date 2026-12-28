//
//  SchemaDifference.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

public enum SchemaDifference: Equatable, Sendable, CustomStringConvertible {
    /// The table is there, but a constraint, a type or a virtual table option in its definition differs.
    case definitionMismatch(table: String)
    case tableMissing(String)
    case tableUnexpected(String)
    case columnMissing(table: String, column: String)
    case columnUnexpected(table: String, column: String)
    case indexMissing(table: String, index: String)
    case indexUnexpected(table: String, index: String)
    case triggerMissing(table: String, trigger: String)
    case triggerUnexpected(table: String, trigger: String)
    
    // MARK: - Property
    public var description: String {
        switch self {
        case let .definitionMismatch(table):
            return "table \(table) is defined differently"
        
        case let .tableMissing(table):
            return "table \(table) is missing"
        
        case let .tableUnexpected(table):
            return "table \(table) is unexpected"
        
        case let .columnMissing(table, column):
            return "column \(table).\(column) is missing"
        
        case let .columnUnexpected(table, column):
            return "column \(table).\(column) is unexpected"
        
        case let .indexMissing(table, index):
            return "index \(table).\(index) is missing"
        
        case let .indexUnexpected(table, index):
            return "index \(table).\(index) is unexpected"
        
        case let .triggerMissing(table, trigger):
            return "trigger \(table).\(trigger) is missing"
        
        case let .triggerUnexpected(table, trigger):
            return "trigger \(table).\(trigger) is unexpected"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
