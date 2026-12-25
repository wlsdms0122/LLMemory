//
//  ActivityWindowTracker.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Divides the retrievals of a session label into activity windows, which end where the silence is longer than the gap.
struct ActivityWindowTracker: Sendable {
    // MARK: - Property
    /// Windows that ended before this time are not continued.
    private static let sealedKey = "activation.sealed_until"
    
    let windowGapSec: Int
    
    // MARK: - Initializer
    // MARK: - Public
    /// The window of a retrieval made at `time`, which then ends no earlier.
    func window(_ db: StoreTransaction, at time: Int, label: String?) throws -> Int {
        guard let window = try FetchLatestActivityWindowOperation(label: label).execute(db),
            time - window.endedAt <= windowGapSec,
            try window.endedAt >= sealedUntil(db)
        else {
            return try InsertActivityWindowOperation(label: label, endedAt: time).execute(db)
        }
        
        try ExtendActivityWindowOperation(id: window.id, endedAt: time).execute(db)
        
        return window.id
    }
    
    /// Keeps the windows that have closed by `now` from being continued under a longer gap than they closed under.
    func seal(_ db: StoreTransaction, now: Int) throws {
        let sealedUntil = max(try sealedUntil(db), now - windowGapSec)
        
        try SetConfigValueOperation(key: Self.sealedKey, value: String(sealedUntil)).execute(db)
    }
    
    // MARK: - Private
    private func sealedUntil(_ db: StoreTransaction) throws -> Int {
        Int(try FetchConfigValueOperation(key: Self.sealedKey, default: "0").execute(db)) ?? 0
    }
}
