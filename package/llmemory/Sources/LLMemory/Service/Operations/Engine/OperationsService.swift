//
//  OperationsService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// `apply` and `dryRun` return failure as a status and do not throw. "rejected" is a request that does not fit the brain,
/// "failed" one that could not be carried out, and "unavailable" one whose database could not be used. None of them
/// keeps anything of the request.
public struct OperationsService: OperationsServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let engine: OperationsEngine
    let reminder: ActionReminder
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, engine: OperationsEngine, reminder: ActionReminder) {
        self.storage = storage
        self.engine = engine
        self.reminder = reminder
    }
    
    // MARK: - Public
    public func apply(
        payloadJSON: String,
        sessionId: SessionId?
    ) async -> OperationsResult {
        // A malformed payload is rejected here so that it never opens the write scope. The string is decoded again
        // inside the scope because `[String: Any]` is not `Sendable`.
        guard engine.decodePayload(payloadJSON) != nil else {
            return OperationsResult(
                status: "rejected",
                operationResults: [],
                error: "payload must be a JSON object",
                rejectedIndex: nil,
                rationale: "",
                recoveryFailed: []
            )
        }
        
        do {
            let result = try await storage.write { db in
                guard let payload = engine.decodePayload(payloadJSON) else {
                    return OperationsResult(
                        status: "rejected",
                        operationResults: [],
                        error: "payload must be a JSON object",
                        rejectedIndex: nil,
                        rationale: "",
                        recoveryFailed: []
                    )
                }
                
                return engine.apply(db, payload, sessionId: sessionId)
            }
            
            return result
        } catch {
            // It could not be begun, or could not be committed and was taken back.
            return OperationsResult(
                status: "unavailable",
                operationResults: [],
                error: "\(error)",
                rejectedIndex: nil,
                rationale: "",
                recoveryFailed: []
            )
        }
    }
    
    /// The answer the request would have, from doing it to a copy of the brain.
    public func dryRun(
        payloadJSON: String,
        sessionId: SessionId?
    ) async -> OperationsDryRunResult {
        do {
            let actions = engine.decodePayload(payloadJSON).map(engine.actions) ?? []
            let governingNotes = try await remind(of: actions, sessionId: sessionId)
            let copy = try await storage.exclusive { try BrainCopy(of: engine.brain.layout) }
            
            defer { copy.remove() }
            
            let session = try await Session.open(home: copy.home.path)
            let trial = OperationsService(
                storage: session.store,
                engine: engine.bound(to: session.context),
                reminder: ActionReminder(session.context)
            )
            
            var result = OperationsDryRunResult(await trial.apply(payloadJSON: payloadJSON, sessionId: sessionId))
            result.governedBy = governingNotes
            
            return result
        } catch {
            return OperationsDryRunResult(
                status: "unavailable",
                operationCount: nil,
                error: "\(error)",
                rejectedIndex: nil
            )
        }
    }
    
    public func remind(of actions: [String], sessionId: SessionId?) async throws -> [GoverningNote] {
        let now = Int(Date().timeIntervalSince1970)
        let notes = try await storage.read { db in
            try reminder.notesDue(db, for: actions, sessionId: sessionId, now: now)
        }
        
        // Most requests have nothing to give, and need no writer's lock.
        guard !notes.isEmpty, sessionId != nil else { return notes }
        
        try await storage.write { db in
            try reminder.record(db, notes, sessionId: sessionId, now: now)
        }
        
        return notes
    }
    
    /// The catalog is owned by code, so reading it needs no connection or session.
    public func operationNames() -> [String] {
        engine.operationNames()
    }
    
    public func operationSchema(_ name: String) -> OperationSchema? {
        engine.operationSchema(name)
    }
    
    // MARK: - Private
}
