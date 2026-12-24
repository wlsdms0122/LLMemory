//
//  Data+ValueConvertible.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import Foundation

extension Data: ValueConvertible {
    public var databaseValue: Value { .blob(self) }
    
    public init?(_ value: Value) {
        guard case let .blob(data) = value else { return nil }
        
        self = data
    }
}
