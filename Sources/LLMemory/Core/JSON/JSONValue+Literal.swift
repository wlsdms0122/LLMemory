//
//  JSONValue+Literal.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

// The literal conformances let a payload be written as a dictionary literal without wrapping each constant. A repeated
// key keeps its last value.
extension JSONValue: ExpressibleByStringLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(stringLiteral value: String) {
        self = .string(value)
    }
    
    // MARK: - Public
    // MARK: - Private
}

extension JSONValue: ExpressibleByIntegerLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(integerLiteral value: Int) {
        self = .integer(value)
    }
    
    // MARK: - Public
    // MARK: - Private
}

extension JSONValue: ExpressibleByFloatLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(floatLiteral value: Double) {
        self = .number(value)
    }
    
    // MARK: - Public
    // MARK: - Private
}

extension JSONValue: ExpressibleByBooleanLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
    
    // MARK: - Public
    // MARK: - Private
}

extension JSONValue: ExpressibleByArrayLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(arrayLiteral elements: JSONValue...) {
        self = .array(elements)
    }
    
    // MARK: - Public
    // MARK: - Private
}

extension JSONValue: ExpressibleByDictionaryLiteral {
    // MARK: - Property
    // MARK: - Initializer
    init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(elements) { _, last in last })
    }
    
    // MARK: - Public
    // MARK: - Private
}
