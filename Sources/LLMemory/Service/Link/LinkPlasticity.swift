//
//  LinkPlasticity.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// How a learned link's strength grows, fades and becomes a weight (LLMEMORY-1).
struct LinkPlasticity: Sendable {
    // MARK: - Property
    let halfLifeDays: Double
    let readGain: Double
    let neighborFloor: Double
    let forgetFloor: Double
    
    private var decay: ExponentialDecay { ExponentialDecay(halfLifeDays: halfLifeDays) }
    
    // MARK: - Initializer
    // MARK: - Public
    func weight(ofStrength strength: Double) -> Double {
        -expm1(-strength)
    }
    
    func strength(ofWeight weight: Double) -> Double {
        -log1p(-weight)
    }
    
    /// What is left of a strength once `seconds` have passed, which is nothing once it weighs less than the forget floor.
    func remaining(of strength: Double, after seconds: Int) -> Double {
        kept(decay.remaining(of: strength, after: seconds))
    }
    
    /// A strength set at one time and a gain dated at another, as one strength at the later of the two.
    func sum(
        _ strength: Double,
        at time: Int,
        gaining gain: Double,
        at gainTime: Int
    ) -> (strength: Double, time: Int) {
        let latest = max(time, gainTime)
        let total = remaining(of: strength, after: latest - time) + decay.remaining(of: gain, after: latest - gainTime)
        
        return (kept(total), latest)
    }
    
    /// What each pair gains from a window in which `noteCount` notes were read.
    func gain(noteCount: Int) -> Double {
        noteCount < 2 ? 0 : readGain / Double(noteCount - 1)
    }
    
    /// What a proposal gives a pair: its confidence, times what a window of the two notes alone would give.
    func proposalStrength(confidence: Double) -> Double {
        confidence * gain(noteCount: 2)
    }
    
    // MARK: - Private
    private func kept(_ strength: Double) -> Double {
        strength >= self.strength(ofWeight: forgetFloor) ? strength : 0
    }
}
