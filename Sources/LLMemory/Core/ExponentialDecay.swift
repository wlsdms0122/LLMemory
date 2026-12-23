//
//  ExponentialDecay.swift
//  LLMemory
//
//  Created by JSilver on 12/24/26.
//

import Foundation

/// A quantity that halves every `halfLifeDays`.
struct ExponentialDecay: Sendable {
    // MARK: - Property
    private static let secondsPerDay = 86_400.0
    
    let halfLifeDays: Double
    
    // MARK: - Initializer
    // MARK: - Public
    func remaining(of quantity: Double, after seconds: Int) -> Double {
        quantity * exp2(-Double(max(0, seconds)) / (halfLifeDays * Self.secondsPerDay))
    }
    
    /// How much a day keeps a quantity where it is.
    func dailyRate(keeping quantity: Double) -> Double {
        quantity * M_LN2 / halfLifeDays
    }
    
    // MARK: - Private
}
