//
//  OperationPayload.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

import Foundation

/// The fields one operation was given, as they came out of its JSON.
struct OperationPayload {
    // MARK: - Property
    let fields: [String: Any]
    
    var name: String? { fields["op"] as? String }
    
    // MARK: - Initializer
    init(_ fields: [String: Any]) {
        self.fields = fields
    }
    
    // MARK: - Public
    subscript(field: String) -> Any? { fields[field] }
    
    /// A text the operation cannot be done without. Its schema refuses a payload that has none, so a throw here means the
    /// schema does not name the field as required.
    func text(_ field: String) throws -> String {
        guard let text = fields[field] as? String else { throw OperationError.textMissing(field) }
        
        return text
    }
    
    // MARK: - Private
}
