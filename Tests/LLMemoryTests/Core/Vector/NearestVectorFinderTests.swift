//
//  NearestVectorFinderTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Testing
import Foundation
@testable import LLMemory

@Suite("NearestVectorFinder Tests")
struct NearestVectorFinderTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("the nearest of each vector are those that holding every two against each other finds")
    func findsWhatEveryPairFinds() {
        // Given
        var generator = SplitMix64(seed: 3)
        let vectors = (0..<600).map { _ in (0..<3).map { _ in Float(generator.nextUnit()) } }
        let sut = NearestVectorFinder(vectors)
        
        // When
        let nearest = sut.nearest(3, threshold: 0.99)
        
        // Then
        let found = nearest.map { hits in Array(hits.sorted(by: isNearer).prefix(3)).map(\.place) }
        
        #expect(found == vectors.indices.map { place in expected(place, vectors, count: 3, threshold: 0.99) })
        #expect(nearest.contains { hits in hits.count < 3 } && nearest.contains { hits in hits.count >= 3 })
    }
    
    // MARK: - Private
    private func expected(_ place: Int, _ vectors: [[Float]], count: Int, threshold: Double) -> [Int] {
        vectors.indices
            .filter { other in other != place }
            .map { other in (place: other, cosine: VectorMath().cosine(vectors[place], vectors[other])) }
            .filter { hit in hit.cosine >= threshold }
            .sorted(by: isNearer)
            .prefix(count)
            .map(\.place)
    }
    
    private func isNearer(_ lhs: (place: Int, cosine: Double), _ rhs: (place: Int, cosine: Double)) -> Bool {
        lhs.cosine != rhs.cosine ? lhs.cosine > rhs.cosine : lhs.place < rhs.place
    }
}
