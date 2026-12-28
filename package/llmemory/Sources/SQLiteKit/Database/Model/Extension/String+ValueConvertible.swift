//
//  String+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

extension String: ValueConvertible {
    public var databaseValue: Value { .text(self) }
    
    public init?(_ value: Value) {
        guard case let .text(text) = value else { return nil }
        
        self = text
    }
}
