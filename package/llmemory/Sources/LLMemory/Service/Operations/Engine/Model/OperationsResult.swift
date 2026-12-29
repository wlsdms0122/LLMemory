//
//  OperationsResult.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct OperationsResult: Encodable, Sendable {
    public enum CodingKeys: String, CodingKey {
        case status, rationale, conflict
        case operationResults = "ops"
        case error
        case rejectedIndex = "rejected_index"
        case recoveryFailed = "recovery_failed"
        case degradedPasses = "degraded_passes"
        case governedBy = "governed_by"
        case danglingCitations = "dangling_citations"
        case removedSections = "removed_sections"
        case standingFlags = "standing_flags"
    }
    
    // MARK: - Property
    public let status: String
    public let operationResults: [OperationOutcome]
    public let error: String
    public let rejectedIndex: Int?
    public let rationale: String
    public let recoveryFailed: [String]
    public let conflict: SplitConflict?
    /// The best-effort passes that failed and were rolled back, each as its name, a colon and what went wrong.
    public internal(set) var degradedPasses: [String]
    /// The notes about what was asked for, given without having been asked for.
    public internal(set) var governedBy: [GoverningNote] = []
    /// What still cites a note that the request ended.
    public let danglingCitations: [DanglingCitation]
    public let removedSections: [RemovedSection]
    public let standingFlags: [StandingFlag]
    
    // MARK: - Initializer
    public init(
        status: String,
        operationResults: [OperationOutcome],
        error: String,
        rejectedIndex: Int?,
        rationale: String,
        recoveryFailed: [String],
        conflict: SplitConflict? = nil,
        degradedPasses: [String] = [],
        danglingCitations: [DanglingCitation] = [],
        removedSections: [RemovedSection] = [],
        standingFlags: [StandingFlag] = []
    ) {
        self.status = status
        self.operationResults = operationResults
        self.error = error
        self.rejectedIndex = rejectedIndex
        self.rationale = rationale
        self.recoveryFailed = recoveryFailed
        self.conflict = conflict
        self.degradedPasses = degradedPasses
        self.danglingCitations = danglingCitations
        self.removedSections = removedSections
        self.standingFlags = standingFlags
    }
    
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(status, forKey: .status)
        try container.encode(rationale, forKey: .rationale)
        try container.encode(operationResults, forKey: .operationResults)
        
        if !error.isEmpty { try container.encode(error, forKey: .error) }
        
        if let rejectedIndex { try container.encode(rejectedIndex, forKey: .rejectedIndex) }
        
        if !recoveryFailed.isEmpty {
            try container.encode(recoveryFailed, forKey: .recoveryFailed)
        }
        
        if let conflict { try container.encode(conflict, forKey: .conflict) }
        
        if !degradedPasses.isEmpty {
            try container.encode(degradedPasses, forKey: .degradedPasses)
        }
        
        if !governedBy.isEmpty { try container.encode(governedBy, forKey: .governedBy) }
        
        if !danglingCitations.isEmpty { try container.encode(danglingCitations, forKey: .danglingCitations) }
        
        if !removedSections.isEmpty { try container.encode(removedSections, forKey: .removedSections) }
        
        if !standingFlags.isEmpty { try container.encode(standingFlags, forKey: .standingFlags) }
    }
    
    // MARK: - Private
}
