//
//  SetOverlapIndexTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("SetOverlapIndex Tests")
struct SetOverlapIndexTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("the sets that share enough are those that holding every two against each other finds", arguments: [0.3, 0.6, 0.85, 1])
    func findsWhatEveryPairFinds(share: Double) {
        // Given
        var generator = SplitMix64(seed: 11)
        let sets = (0..<120).map { _ in
            Set((0..<Int.random(in: 0...12, using: &generator)).map { _ in "word\(Int.random(in: 0..<25, using: &generator))" })
        }
        let sut = SetOverlapIndex(sets)
        
        // When
        let found = sut.alike(share: share) { shared, count, otherCount in Double(shared) >= share * Double(min(count, otherCount)) }
        
        // Then
        let expected = sets.indices.filter { left in
            sets.indices.contains { right in
                let smaller = min(sets[left].count, sets[right].count)
                
                return left != right && smaller > 0
                    && Double(sets[left].intersection(sets[right]).count) >= share * Double(smaller)
            }
        }
        
        #expect(found == Set(expected))
        #expect(!found.isEmpty && found.count < sets.count)
    }
    
    @Test("two sets share as many words as their intersection has")
    func countsTheIntersection() {
        // Given
        let sut = SetOverlapIndex([["boat", "harbor", "lamp"], ["harbor", "lamp", "orchard", "river"], ["stone"]])
        
        // When
        
        // Then
        #expect(sut.overlap(0, 1) == 2)
        #expect(sut.overlap(1, 2) == 0)
    }
    
    // MARK: - Public
    // MARK: - Private
}
