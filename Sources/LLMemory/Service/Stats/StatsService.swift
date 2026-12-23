//
//  StatsService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

// Stats-domain service — pure observation of the corpus and its activation
// traces.
public struct StatsService: StatsServiceable {
    // MARK: - Property
    let storage: any StoreAccessible

    // MARK: - Initializer
    init(storage: any StoreAccessible) {
        self.storage = storage
    }

    // MARK: - Public
    public func noteStats(
        id: String
    ) async throws -> NoteStats? {
        try await storage.run(NoteStatsOperation(id: id))
    }

    public func prefixStats(
        prefix: String
    ) async throws -> PrefixStats {
        try await storage.run(PrefixStatsOperation(prefix: prefix))
    }

    public func overallStats() async throws -> OverallStats {
        try await storage.run(OverallStatsOperation())
    }

    // MARK: - Private
}
