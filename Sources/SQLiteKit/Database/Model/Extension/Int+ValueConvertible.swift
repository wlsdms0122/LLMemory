//
//  Int+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

extension Int: ValueConvertible {
    public var databaseValue: Value { .integer(Int64(self)) }
    
    public init?(_ value: Value) {
        guard let number = Int64(value) else { return nil }
        
        self.init(number)
    }
}
