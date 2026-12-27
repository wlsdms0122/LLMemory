//
//  Operations.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

public struct Operations {
    // MARK: - Property
    let service: any OperationsServiceable
    
    // MARK: - Initializer
    init(service: any OperationsServiceable) {
        self.service = service
    }
    
    // MARK: - Public
    public func apply(
        payloadJSON: String,
        sessionId: SessionId? = nil
    ) async -> OperationsResult {
        await service.apply(
            payloadJSON: payloadJSON,
            sessionId: sessionId
        )
    }
    
    public func dryRun(
        payloadJSON: String,
        sessionId: SessionId? = nil
    ) async -> OperationsDryRunResult {
        await service.dryRun(
            payloadJSON: payloadJSON,
            sessionId: sessionId
        )
    }
    
    /// The notes about an operation the caller is looking into, less those its session has in mind.
    public func remind(of operation: String, sessionId: SessionId? = nil) async throws -> [GoverningNote] {
        try await service.remind(of: [operation], sessionId: sessionId)
    }
    
    /// Catalog reads are code-owned and connection-free; they live on the facade
    /// so the CLI has one entry per domain. Constructing Brain for them costs a
    /// silently-tolerated warm attempt — lightening the constructor rides the
    /// Path/Config globals debt.
    public func operationNames() -> [String] {
        service.operationNames()
    }
    
    public func operationSchema(_ name: String) -> OperationSchema? {
        service.operationSchema(name)
    }
    
    // MARK: - Private
}
