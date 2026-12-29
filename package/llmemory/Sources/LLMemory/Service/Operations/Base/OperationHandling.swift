//
//  OperationHandling.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// One operation: the fields it takes, whether it can be done as things stand, and doing it inside a scope the engine
/// opened. Each is asked for when the operations before it are done, so none has to tell what they will leave.
///
/// `touches` gives every file `write` may change, so that the engine can put them back.
protocol OperationHandling: Sendable {
    var schema: OperationSchema { get }
    
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String?
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any]
    
    /// The notes it ends. A note can be ended without its file, where any other change of it is a change of the file.
    func ends(_ operation: OperationPayload) -> [String]
    
    /// The notes of which it dismisses a finding.
    func dismisses(_ operation: OperationPayload) -> [String]
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL]
    
    /// The sections `write` will take out that the operation does not name. Asked before it, like `touches`.
    func removes(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [RemovedSection]
}

extension OperationHandling {
    func ends(_ operation: OperationPayload) -> [String] { [] }
    
    func dismisses(_ operation: OperationPayload) -> [String] { [] }
    
    func touches(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [URL] { [] }
    
    func removes(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [RemovedSection] { [] }
}
