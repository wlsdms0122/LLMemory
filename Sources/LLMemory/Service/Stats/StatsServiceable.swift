//
//  StatsServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Read-only counts and distributions over the catalog.
protocol StatsServiceable: Sendable {
    func noteStats(id: String) async throws -> NoteStats?
    
    func prefixStats(prefix: String) async throws -> PrefixStats
    
    func overallStats() async throws -> OverallStats
}
