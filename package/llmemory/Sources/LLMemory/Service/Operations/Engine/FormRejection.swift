//
//  FormRejection.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

/// Why a request was refused before any of its operations was looked at with the brain. The index is nil when the fault
/// is of no one operation.
struct FormRejection: Error {
    // MARK: - Property
    let index: Int?
    let message: String
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
