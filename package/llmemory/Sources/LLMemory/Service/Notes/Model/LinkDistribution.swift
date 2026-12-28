//
//  LinkDistribution.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

public struct LinkDistribution: Sendable {
    // MARK: - Property
    public let byKind: [(kind: String, count: Int, min: Double, avg: Double, max: Double)]
    public let weightBuckets: [String: Int]
    public let topDegree: [(id: String, title: String, degree: Int)]
    
    // MARK: - Initializer
    init(_ links: [WeighedLink], topDegree: [(id: String, title: String, degree: Int)]) {
        byKind = Dictionary(grouping: links) { weighed in weighed.link.kind }
            .sorted { lhs, rhs in lhs.key < rhs.key }
            .map { kind, links in
                let weights = links.map(\.weight)
                let average = weights.reduce(0, +) / Double(weights.count)
                
                return (
                    kind: kind,
                    count: weights.count,
                    min: weights.min() ?? 0,
                    avg: round(average * 1000) / 1000,
                    max: weights.max() ?? 0
                )
            }
        weightBuckets = [
            "[0.0-0.3)": links.count { link in link.weight < 0.3 },
            "[0.3-0.6)": links.count { link in link.weight >= 0.3 && link.weight < 0.6 },
            "[0.6-0.9)": links.count { link in link.weight >= 0.6 && link.weight < 0.9 },
            "[0.9- ]": links.count { link in link.weight >= 0.9 }
        ]
        self.topDegree = topDegree
    }
    
    // MARK: - Public
    // MARK: - Private
}
