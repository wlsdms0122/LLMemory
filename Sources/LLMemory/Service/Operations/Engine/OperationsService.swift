//
//  OperationsService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Ops-domain service — the mutation surface. apply runs the atomic write
/// transaction; the op catalog is code-owned and needs no connection.
/// The ops contract is "failure is a status, not an exception": connect/lock
/// errors are normalized here as "unavailable" — a first-class state distinct
/// from "failed" (ran and rolled back) and "rejected" (payload refused),
/// because the database could not be used and nothing of the request was kept.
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
        // Shape rejection happens before any lock — a malformed payload must
        // not open the write scope. The string is decoded again inside the
        // scope because [String: Any] cannot cross the Sendable wall.
        guard engine.decodePayload(payloadJSON) != nil else {
            return OperationsResult(
                status: "rejected",
                opResults: [],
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
                        opResults: [],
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
                opResults: [],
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
                opCount: nil,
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
    
    /// Code-owned catalog — no connection, no session. Callable directly by any
    /// surface (the CLI included).
    public func operationNames() -> [String] {
        engine.operationNames()
    }
    
    public func operationSchema(_ name: String) -> OperationSchema? {
        engine.operationSchema(name)
    }
    
    // MARK: - Private
}
