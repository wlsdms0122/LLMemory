//
//  ParameterCache.swift
//  LLMemory
//
//  Created by JSilver on 8/16/26.
//

import Foundation

/// One brain's warmed copy of committed parameter state. It is a class because `Config` and `Genes` are passed as
/// values, and a `Genes` borrowed for a shadow replay must keep reading the same warmed genome as its source.
/// The lock makes `@unchecked Sendable` on the holders true. The read scope has no gate, and a Dictionary read racing a
/// write is corrupted, not merely stale.
final class ParameterCache: @unchecked Sendable {
    // MARK: - Property
    private let lock = NSLock()
    
    private var config: [String: String] = [:]
    private var genes: [String: Double] = [:]
    
    // MARK: - Initializer
    // MARK: - Public
    func configValue(_ key: String) -> String? {
        lock.lock()
        
        defer { lock.unlock() }
        
        return config[key]
    }
    
    func geneValue(_ id: String) -> Double? {
        lock.lock()
        
        defer { lock.unlock() }
        
        return genes[id]
    }
    
    /// Both maps are replaced under one lock hold because they were read together. Updating them separately could
    /// expose new config beside old genes, a state the database never held.
    func warm(config: [String: String], genes: [String: Double]) {
        lock.lock()
        
        defer { lock.unlock() }
        
        self.config = config
        self.genes = genes
    }
    
    // MARK: - Private
}
