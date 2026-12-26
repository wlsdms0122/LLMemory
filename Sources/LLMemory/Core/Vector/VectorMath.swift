//
//  VectorMath.swift
//  LLMemory
//
//  Created by JSilver on 8/9/26.
//

import Foundation

/// Pure numerics: how a matrix of weights is told from chance, and how alike two vectors are. What the rows mean is the
/// caller's.
struct VectorMath: Sendable {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// The positive pointwise mutual information of a symmetric matrix of weights: how much more a pair weighs than its
    /// rows would by chance, and nothing when it weighs less. `row` gives the entries of a row that are not zero.
    func ppmi(count: Int, row: (Int) -> [(column: Int, value: Double)]) -> SymmetricMatrix {
        let sums = (0..<count).map { index in row(index).reduce(0) { sum, entry in sum + entry.value } }
        let total = sums.reduce(0, +)
        
        return SymmetricMatrix(count: count) { index in
            row(index).map { entry in
                (entry.column, max(0, log((entry.value * total) / (sums[index] * sums[entry.column]))))
            }
        }
    }
    
    func cosine(_ lhs: [Float], _ rhs: [Float]) -> Double {
        guard lhs.count == rhs.count, !lhs.isEmpty else { return 0 }

        var dot = 0.0
        var lhsNorm = 0.0
        var rhsNorm = 0.0

        for index in 0..<lhs.count {
            dot += Double(lhs[index]) * Double(rhs[index])
            lhsNorm += Double(lhs[index]) * Double(lhs[index])
            rhsNorm += Double(rhs[index]) * Double(rhs[index])
        }

        if lhsNorm == 0 || rhsNorm == 0 { return 0 }

        return dot / (lhsNorm.squareRoot() * rhsNorm.squareRoot())
    }

    // MARK: - Private
}
