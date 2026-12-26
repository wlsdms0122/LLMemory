//
//  SplitMix64.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// A generator that gives the same numbers for the same seed, so that what is computed from them is the same each time.
struct SplitMix64: RandomNumberGenerator {
    // MARK: - Property
    private var state: UInt64
    
    // MARK: - Initializer
    init(seed: UInt64) {
        state = seed
    }
    
    // MARK: - Public
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        
        return mixed ^ (mixed >> 31)
    }
    
    /// A number from -1 to 1.
    mutating func nextUnit() -> Double {
        Double.random(in: -1...1, using: &self)
    }
    
    // MARK: - Private
}
