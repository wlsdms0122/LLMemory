//
//  Double+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

extension Double: ValueConvertible {
    public var databaseValue: Value { .real(self) }
    
    public init?(_ value: Value) {
        switch value {
        case let .real(number):
            self = number
            
        case let .integer(number):
            self.init(number)
            
        default:
            return nil
        }
    }
}
