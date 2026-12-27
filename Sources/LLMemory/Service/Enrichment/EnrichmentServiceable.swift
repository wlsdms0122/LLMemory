//
//  EnrichmentServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Read access to the semantic layer's state: term validation, association edges and how many each producer proposed.
protocol EnrichmentServiceable: Sendable {
    func status() async throws -> EnrichmentStatus
}
