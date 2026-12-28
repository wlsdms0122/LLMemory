//
//  Arguments+Literal.swift
//  SQLiteKit
//
//  Created by JSilver on 12/28/26.
//

extension Arguments: ExpressibleByArrayLiteral {
    // MARK: - Property
    // MARK: - Initializer
    public init(arrayLiteral elements: (any ValueConvertible)?...) {
        self.init(elements)
    }
    
    // MARK: - Public
    // MARK: - Private
}
