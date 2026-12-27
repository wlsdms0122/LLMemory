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
    
    /// Catalog reads come from code and need no connection. They are on this facade so that the CLI has one entry per
    /// domain. Building `Brain` for them still attempts a warm, and a failure there is silently tolerated.
    public func operationNames() -> [String] {
        service.operationNames()
    }
    
    public func operationSchema(_ name: String) -> OperationSchema? {
        service.operationSchema(name)
    }
    
    // MARK: - Private
}
