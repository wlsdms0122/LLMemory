//
//  OperationSchemaTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("OperationSchema Tests", .serialized)
struct OperationSchemaTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("an operation without a field it requires is refused, and the field is named", arguments: [
        (#"[{"op":"delete_note","id":"harbor"}]"#, "reason"),
        (#"[{"op":"create_note","id":"orchard","title":"t","summary":"s","tags":["t"]}]"#, "content")
    ])
    func missingFieldIsRefused(operations: String, field: String) throws {
        // Given
        home.createNote(id: "harbor")
        
        // When
        let result = home.apply(try home.operations(operations))
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("missing/empty field: \(field)"), "\(result.error)")
    }
    
    @Test("every field that is named like an id says that it names a note")
    func idFieldsDeclareTheirRole() {
        // Given
        
        // When
        let undeclared = home.operationsEngine.registry.handlers.flatMap { name, handler in
            handler.schema.fields
                .filter { field in field.role == .plain && Self.isNamedLikeAnId(field.name) }
                .map { field in "\(name).\(field.name)" }
        }
        
        // Then
        #expect(undeclared.isEmpty, "\(undeclared.sorted())")
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func isNamedLikeAnId(_ name: String) -> Bool {
        ["id", "ids", "src", "dst", "into"].contains(name) || name.hasSuffix("_id") || name.hasSuffix("_ids")
    }
}
