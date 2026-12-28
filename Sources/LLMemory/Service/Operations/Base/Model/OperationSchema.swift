//
//  OperationSchema.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct OperationSchema: Sendable, Encodable {
    // MARK: - Property
    public let summary: String
    public let fields: [OperationField]
    public let example: String
    
    public var requiredNames: [String] { fields.filter(\.required).map(\.name) }
    
    // MARK: - Initializer
    // MARK: - Public
    func requiredNames(given operation: OperationPayload) -> [String] {
        fields.filter { field in
            guard field.required else { return false }
            
            if let waiver = field.requiredUnless,
                let value = operation[waiver] as? String, !value.isEmpty {
                return false
            }
            
            return true
        }.map(\.name)
    }
    
    /// The first field that has to be a text and is given as something else, by its name.
    func mistypedText(in operation: OperationPayload) -> String? {
        for field in fields {
            switch field.role {
            case .text, .noteId:
                if !isText(operation[field.name]) { return field.name }
            
            case .childSpecs:
                for child in operation[field.name] as? [[String: Any]] ?? [] {
                    for name in ["id", "title", "summary", "priority", "content_prefix"] where !isText(child[name]) {
                        return "\(field.name).\(name)"
                    }
                }
            
            case .noteIdList, .plain:
                break
            }
        }
        
        return nil
    }
    
    /// The entries of `op` that are not schema fields, `op` or `rationale`. For ops that author a note, these are
    /// custom frontmatter fields meant for the note.
    func undeclaredFields(in operation: OperationPayload) -> [String: Any] {
        let declared = Set(fields.map(\.name)).union(["op", "rationale"])
        
        return operation.fields.filter { entry in !declared.contains(entry.key) }
    }
    
    /// Whether the payload carries what this schema says it must. The list of
    /// required names is the schema's own answer to the same payload, so asking
    /// and answering stay in one place.
    func missingRequiredField(in operation: OperationPayload) -> String? {
        for field in requiredNames(given: operation) {
            if operation[field] == nil { return "missing/empty field: \(field)" }
            
            if let value = operation[field] as? String, value.isEmpty {
                return "missing/empty field: \(field)"
            }
            
            if operation[field] is NSNull { return "missing/empty field: \(field)" }
        }
        
        return nil
    }
    
    // MARK: - Private
    /// Null is as if the field were not given.
    private func isText(_ value: Any?) -> Bool {
        value == nil || value is String || value is NSNull
    }
}
