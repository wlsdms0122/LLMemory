//
//  StatsService.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Stats-domain service — pure observation of the corpus and its activation
/// traces.
public struct StatsService: StatsServiceable {
    // MARK: - Property
    let storage: any StoreAccessible
    let brain: BrainContext
    
    // MARK: - Initializer
    init(storage: any StoreAccessible, brain: BrainContext) {
        self.storage = storage
        self.brain = brain
    }
    
    // MARK: - Public
    public func noteStats(
        id: String
    ) async throws -> NoteStats? {
        try await storage.read { db in
            let links = try LinkReader(plasticity: LinkPlasticity(brain.genes))
                .links(db, touching: [id], at: Int(Date().timeIntervalSince1970))
            
            return try NoteStatsOperation(id: id, linkCount: links.count).execute(db)
        }
    }
    
    public func prefixStats(
        prefix: String
    ) async throws -> PrefixStats {
        try await storage.run(PrefixStatsOperation(prefix: prefix))
    }
    
    public func overallStats() async throws -> OverallStats {
        let endedFrom = Int(Date().timeIntervalSince1970) - ActivationTuning(brain).retentionSec
        
        return try await storage.run(OverallStatsOperation(endedFrom: endedFrom))
    }
    
    // MARK: - Private
}
