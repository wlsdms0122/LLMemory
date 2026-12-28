//
//  BoundOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

/// An operation of a request with the handler that does it.
struct BoundOperation {
    // MARK: - Property
    let name: String
    let payload: OperationPayload
    let handler: any OperationHandling
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
