//
//  JSONValue.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// A JSON value limited to the cases below. Decoding a `null` throws. `integer` and `number` are separate cases because
/// a reader that asks for `integer` gets nil from a `number`.
enum JSONValue: Codable, Sendable, Hashable {
    // MARK: - Property
    case string(String)
    case integer(Int)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    
    // MARK: - Initializer
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        // Ordered by how narrow the type is: an integer decoded as a double
        // is a value that stopped being an integer on the way through.
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }
    
    init(_ values: [String]) {
        self = .array(values.map { value in .string(value) })
    }
    
    // MARK: - Public
    /// The reader's side of the integer/number split: a field written as one
    /// is asked for as one, and a payload that carries something else answers
    /// nothing rather than a number that was never meant to be an index.
    var integer: Int? {
        guard case let .integer(value) = self else { return nil }
        
        return value
    }
    
    var string: String? {
        guard case let .string(value) = self else { return nil }
        
        return value
    }
    
    /// Nil unless this is an array of strings only. One non-string member refuses the whole array, so a caller never
    /// gets a silently shortened list.
    var strings: [String]? {
        guard case let .array(values) = self else { return nil }
        
        return try? values.map { value in
            guard case let .string(text) = value else { throw JSONValueMismatch() }
            
            return text
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        
        switch self {
        case let .string(value): try container.encode(value)
        case let .integer(value): try container.encode(value)
        case let .number(value): try container.encode(value)
        case let .bool(value): try container.encode(value)
        case let .array(value): try container.encode(value)
        case let .object(value): try container.encode(value)
        }
    }
    
    // MARK: - Private
}

/// Thrown to abandon the map in `strings` at a non-string member. `try?` there turns it into nil.
private struct JSONValueMismatch: Error {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

// The literal conformances let a payload be written as a dictionary literal without wrapping each constant. A repeated
// key keeps its last value.
extension JSONValue: ExpressibleByStringLiteral {
    init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension JSONValue: ExpressibleByIntegerLiteral {
    init(integerLiteral value: Int) {
        self = .integer(value)
    }
}

extension JSONValue: ExpressibleByFloatLiteral {
    init(floatLiteral value: Double) {
        self = .number(value)
    }
}

extension JSONValue: ExpressibleByBooleanLiteral {
    init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension JSONValue: ExpressibleByArrayLiteral {
    init(arrayLiteral elements: JSONValue...) {
        self = .array(elements)
    }
}

extension JSONValue: ExpressibleByDictionaryLiteral {
    init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(elements) { _, last in last })
    }
}
