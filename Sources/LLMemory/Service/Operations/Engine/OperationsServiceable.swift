//
//  OperationsServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The write door. Every mutation enters as an op payload, is validated against its schema, and lands as one
/// transaction or not at all.
/// Keep the dispatching engine off this protocol, or any holder could reach everything the engine holds. A new
/// capability, such as a scope-level apply, belongs here as a method.
protocol OperationsServiceable: Sendable {
    func apply(
        payloadJSON: String,
        sessionId: SessionId?
    ) async -> OperationsResult
    
    func dryRun(
        payloadJSON: String,
        sessionId: SessionId?
    ) async -> OperationsDryRunResult
    
    /// Gives the notes that govern any of the actions, less those the session was given or opened a moment ago.
    func remind(of actions: [String], sessionId: SessionId?) async throws -> [GoverningNote]
    
    func operationNames() -> [String]
    
    func operationSchema(_ name: String) -> OperationSchema?
}
