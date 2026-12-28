//
//  ParameterCache.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// One brain's warmed copy of committed parameter state. It is a class because `Genes` is passed as a
/// value, and one borrowed for a shadow replay must keep reading the same warmed genome as its source.
/// The lock makes `@unchecked Sendable` on the holders true. The read scope has no gate, and a Dictionary read racing a
/// write is corrupted, not merely stale.
final class ParameterCache: @unchecked Sendable {
    // MARK: - Property
    private let lock = NSLock()
    
    private var genes: [String: Double] = [:]
    
    // MARK: - Initializer
    // MARK: - Public
    func geneValue(_ id: String) -> Double? {
        lock.lock()
        
        defer { lock.unlock() }
        
        return genes[id]
    }
    
    func warm(genes: [String: Double]) {
        lock.lock()
        
        defer { lock.unlock() }
        
        self.genes = genes
    }
    
    // MARK: - Private
}
