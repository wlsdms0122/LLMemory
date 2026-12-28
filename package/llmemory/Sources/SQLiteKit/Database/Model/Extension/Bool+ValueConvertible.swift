//
//  Bool+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

extension Bool: ValueConvertible {
    public var databaseValue: Value { .integer(self ? 1 : 0) }
    
    public init?(_ value: Value) {
        guard case let .integer(number) = value else { return nil }
        
        self = number != 0
    }
}
