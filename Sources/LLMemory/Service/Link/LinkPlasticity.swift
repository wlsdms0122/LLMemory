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
    private static let secondsPerDay = 86_400.0
    
    /// How far toward the neighbor floor a proposal of full confidence reaches.
    private static let proposalReach = 0.9
    
    let halfLifeDays: Double
    let readGain: Double
    let neighborFloor: Double
    let proposedInitialWeight: Double
    let forgetFloor: Double
    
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
        kept(decayed(strength, after: seconds))
    }
    
    /// A strength set at one time and a gain dated at another, as one strength at the later of the two.
    func sum(
        _ strength: Double,
        at time: Int,
        gaining gain: Double,
        at gainTime: Int
    ) -> (strength: Double, time: Int) {
        let latest = max(time, gainTime)
        let total = remaining(of: strength, after: latest - time) + decayed(gain, after: latest - gainTime)
        
        return (kept(total), latest)
    }
    
    /// What each pair gains from a window in which `noteCount` notes were read.
    func gain(noteCount: Int) -> Double {
        noteCount < 2 ? 0 : readGain / Double(noteCount - 1)
    }
    
    func proposalStrength(confidence: Double) -> Double {
        guard proposedInitialWeight < neighborFloor else {
            return strength(ofWeight: Self.proposalReach * neighborFloor)
        }
        
        let span = neighborFloor - proposedInitialWeight
        
        return strength(ofWeight: proposedInitialWeight + span * confidence * Self.proposalReach)
    }
    
    // MARK: - Private
    private func decayed(_ strength: Double, after seconds: Int) -> Double {
        strength * exp2(-Double(max(0, seconds)) / (halfLifeDays * Self.secondsPerDay))
    }
    
    private func kept(_ strength: Double) -> Double {
        strength >= self.strength(ofWeight: forgetFloor) ? strength : 0
    }
}
