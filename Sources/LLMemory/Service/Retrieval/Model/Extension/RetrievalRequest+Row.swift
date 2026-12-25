//
//  RetrievalRequest+Row.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Foundation

extension RetrievalRequest {
    // MARK: - Property
    var conditionsJSON: String? { conditions.map(Self.json) }
    
    var partsJSON: String? { parts.map(Self.json) }
    
    // MARK: - Initializer
    /// Nothing for a kind this build does not know.
    init?(_ row: RetrievalRow) {
        guard let kind = RetrievalKind(rawValue: row.kind) else { return nil }
        
        self.init(
            kind: kind,
            text: row.text,
            isExpression: row.isExpression,
            conditions: row.conditions.flatMap(Self.value),
            form: row.form.flatMap(ReadingForm.init),
            parts: row.parts.flatMap(Self.value)
        )
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func json(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        
        // Strings, integers and booleans always have a spelling in JSON.
        return String(decoding: try! encoder.encode(value), as: UTF8.self)
    }
    
    private static func value<Value: Decodable>(_ json: String) -> Value? {
        try? JSONDecoder().decode(Value.self, from: Data(json.utf8))
    }
}
