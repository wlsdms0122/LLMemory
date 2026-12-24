//
//  Int64+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

extension Int64: ValueConvertible {
    public var databaseValue: Value { .integer(self) }
    
    public init?(_ value: Value) {
        switch value {
        case let .integer(number):
            self = number
            
        // SUM and ROUND answer a whole number as REAL.
        case let .real(number):
            self.init(exactly: number)
            
        default:
            return nil
        }
    }
}
