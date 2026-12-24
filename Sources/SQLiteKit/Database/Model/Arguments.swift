//
//  Arguments.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// The values for a statement's placeholders, in order.
public struct Arguments: ExpressibleByArrayLiteral {
    // MARK: - Property
    let values: [Value]
    
    // MARK: - Initializer
    public init(_ values: [(any ValueConvertible)?]) {
        self.values = values.map { value in value?.databaseValue ?? .null }
    }
    
    public init(arrayLiteral elements: (any ValueConvertible)?...) {
        self.init(elements)
    }
    
    // MARK: - Public
    // MARK: - Private
}
