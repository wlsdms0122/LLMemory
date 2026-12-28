//
//  StoreReadOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

/// An operation that only reads. It declares the fact rather than enforcing it: running alone it is given the read
/// connection, where SQLite refuses a write.
public protocol StoreReadOperation: StoreOperation { }

public extension StoreReadOperation {
    var readOnly: Bool { true }
}
