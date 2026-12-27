//
//  ConfigSeam.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/10/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit

// Test-only config writer — production mutates config through an operation
// inside a scope. A fixture commits the row and then re-reads the caches the
// way a write scope does, so what the test set up and what the process holds
// come from the same place.
extension Config {
    static func set(_ session: Session, _ key: String, value: Any) async throws {
        // Rendered before the write: the row carries text, and the closure that
        // stores it crosses a concurrency boundary that `Any` cannot.
        let text = "\(value)"
        
        try await session.store.driver.connect().write { db in
            try SetMetaValueOperation(key: ConfigKey.prefix + key, value: text).execute(db)
        }
        
        await session.rewarm()
    }
}
