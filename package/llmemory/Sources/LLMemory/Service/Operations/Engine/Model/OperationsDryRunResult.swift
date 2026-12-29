//
//  OperationsDryRunResult.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct OperationsDryRunResult: Encodable, Sendable {
    public enum CodingKeys: String, CodingKey {
        case status
        case operationCount = "op_count"
        case error
        case rejectedIndex = "rejected_index"
        case governedBy = "governed_by"
        case danglingCitations = "dangling_citations"
        case removedSections = "removed_sections"
        case standingFlags = "standing_flags"
    }
    
    // MARK: - Property
    public let status: String
    public let operationCount: Int?
    public let error: String?
    public let rejectedIndex: Int?
    /// The notes about what was asked for, given without having been asked for.
    public internal(set) var governedBy: [GoverningNote] = []
    /// What would still cite a note that the request ends.
    public let danglingCitations: [DanglingCitation]
    public let removedSections: [RemovedSection]
    public let standingFlags: [StandingFlag]
    
    // MARK: - Initializer
    init(
        status: String,
        operationCount: Int?,
        error: String?,
        rejectedIndex: Int?,
        danglingCitations: [DanglingCitation] = [],
        removedSections: [RemovedSection] = [],
        standingFlags: [StandingFlag] = []
    ) {
        self.status = status
        self.operationCount = operationCount
        self.error = error
        self.rejectedIndex = rejectedIndex
        self.danglingCitations = danglingCitations
        self.removedSections = removedSections
        self.standingFlags = standingFlags
    }
    
    init(_ result: OperationsResult) {
        self.init(
            status: result.status,
            operationCount: result.status == "ok" ? result.operationResults.count : nil,
            error: result.error.isEmpty ? nil : result.error,
            rejectedIndex: result.rejectedIndex,
            danglingCitations: result.danglingCitations,
            removedSections: result.removedSections,
            standingFlags: result.standingFlags
        )
    }
    
    // MARK: - Public
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(status, forKey: .status)
        
        if let operationCount { try container.encode(operationCount, forKey: .operationCount) }
        
        if let error { try container.encode(error, forKey: .error) }
        
        if let rejectedIndex { try container.encode(rejectedIndex, forKey: .rejectedIndex) }
        
        if !governedBy.isEmpty { try container.encode(governedBy, forKey: .governedBy) }
        
        if !danglingCitations.isEmpty { try container.encode(danglingCitations, forKey: .danglingCitations) }
        
        if !removedSections.isEmpty { try container.encode(removedSections, forKey: .removedSections) }
        
        if !standingFlags.isEmpty { try container.encode(standingFlags, forKey: .standingFlags) }
    }
    
    // MARK: - Private
}
