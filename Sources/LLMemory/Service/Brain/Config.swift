//
//  Config.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// One brain's configuration, read only from its warmed parameter cache. It is a value, so each live brain in a process
/// has its own. The cache is `[String: String]`, so a sentinel stands for a row with no value. Keep writing and reading
/// that sentinel in this type so the two cannot drift apart.
struct Config: Sendable {
    // MARK: - Property
    static let nilSentinel = "\u{0}__NIL__"
    
    private let cache: ParameterCache
    
    // MARK: - Initializer
    init(cache: ParameterCache) {
        self.cache = cache
    }
    
    // MARK: - Public
    /// Committed rows in the form the cache holds them, so how an unset value
    /// is spelled stays a fact about this type.
    static func cached(_ rows: [String: String?]) -> [String: String] {
        rows.mapValues { value in value ?? nilSentinel }
    }
    
    func getInt(_ key: String, default defaultValue: Int) -> Int {
        guard let raw = fetch(key) else { return defaultValue }
        
        return Int(raw) ?? defaultValue
    }
    
    func getDouble(_ key: String, default defaultValue: Double) -> Double {
        guard let raw = fetch(key) else { return defaultValue }
        
        return Double(raw) ?? defaultValue
    }
    
    /// Returns nil when there is no usable number, for callers that own a fallback the config layer should not know,
    /// such as a gene's wild type.
    func double(_ key: String) -> Double? {
        guard let raw = fetch(key) else { return nil }
        
        return Double(raw)
    }
    
    func getString(_ key: String, default defaultValue: String) -> String {
        fetch(key) ?? defaultValue
    }
    
    func getBool(_ key: String, default defaultValue: Bool) -> Bool {
        guard let raw = fetch(key) else { return defaultValue }
        
        return ["1", "true", "yes"].contains(raw.lowercased())
    }
    
    // MARK: - Private
    private func fetch(_ key: String) -> String? {
        // Cache-only: the Session that owns this home warms it at construction
        // and again at the end of every write scope.
        guard let value = cache.configValue(key) else { return nil }
        
        return value == Self.nilSentinel ? nil : value
    }
}
