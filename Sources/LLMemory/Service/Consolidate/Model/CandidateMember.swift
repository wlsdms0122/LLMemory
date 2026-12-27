//
//  CandidateMember.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// One note as a candidate-family member — shared by cluster, missing-edge
/// and near-duplicate findings.
public struct CandidateMember: Sendable {
    // MARK: - Property
    public let id: String
    public let title: String
    public let summary: String?
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
