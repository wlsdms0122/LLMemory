//
//  MemoryHome+Operation.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory

extension MemoryHome {
    // MARK: - Public
    /// Takes operations the way the command does, as JSON, in a transaction of its own.
    @discardableResult
    func apply(_ operations: [[String: Any]]) -> OperationsResult {
        do {
            let payload = try payload(of: operations)
            
            return try connection().write { db in
                let result = operationsEngine.apply(db, payload)
                
                try brain.loadCommitted(db)
                
                return result
            }
        } catch {
            return OperationsResult(
                status: "failed",
                opResults: [],
                error: "\(error)",
                rejectedIndex: nil,
                rationale: "",
                recoveryFailed: []
            )
        }
    }
    
    @discardableResult
    func apply(_ operation: [String: Any]) -> OperationsResult {
        apply([operation])
    }
    
    func dryRun(_ operations: [[String: Any]]) -> OperationsDryRunResult {
        do {
            let payload = try payload(of: operations)
            
            return try readScope { db in operationsEngine.dryRun(db, payload) }
        } catch {
            return OperationsDryRunResult(status: "failed", opCount: nil, error: "\(error)", rejectedIndex: nil)
        }
    }
    
    /// The operations a test gives as JSON, which an argument of a test can hold.
    func operations(_ json: String) throws -> [[String: Any]] {
        guard let operations = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]] else {
            throw TestFailure("not a list of operations: \(json)")
        }
        
        return operations
    }
    
    @discardableResult
    func createNote(
        id: String,
        title: String = "title",
        summary: String = "summary",
        tags: [String]? = nil,
        content: String = "## A\nbody\n",
        fields: [String: Any] = [:]
    ) -> OperationsResult {
        var operation: [String: Any] = [
            "op": "create_note",
            "id": id,
            "title": title,
            "summary": summary,
            "tags": tags ?? ["flow"],
            "content": content
        ]
        
        for (key, value) in fields { operation[key] = value }
        
        return apply(operation)
    }
    
    // MARK: - Private
    private func payload(of operations: [[String: Any]]) throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: ["ops": operations, "rationale": "test"])
        let json = String(decoding: data, as: UTF8.self)
        
        guard let payload = operationsEngine.decodePayload(json) else { throw TestFailure("not a payload: \(json)") }
        
        return payload
    }
}
