//
//  NearestVectorFinder.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Accelerate

/// For each of some vectors, the others that point most nearly the same way.
struct NearestVectorFinder: Sendable {
    // MARK: - Property
    /// How many vectors are held against all of them at a time.
    private static let blockSize = 256
    /// More than what rounding moves a cosine by when it is worked out in another order.
    private static let margin = 1e-9
    private let vectors: [[Float]]
    /// The vectors at length one, one after another.
    private let units: [Double]
    private let dimension: Int
    private let vectorMath = VectorMath()
    
    // MARK: - Initializer
    /// The vectors are of one dimension.
    init(_ vectors: [[Float]]) {
        self.vectors = vectors
        dimension = vectors.first?.count ?? 0
        units = vectors.flatMap { vector in
            let length = vector.reduce(0) { sum, value in sum + Double(value) * Double(value) }.squareRoot()
            
            return vector.map { value in length == 0 ? 0 : Double(value) / length }
        }
    }
    
    // MARK: - Public
    /// By place, those whose cosine is at least `threshold`, with it. At least the `count` nearest are among them, and
    /// others that may be as near.
    func nearest(_ count: Int, threshold: Double) -> [[(place: Int, cosine: Double)]] {
        stride(from: 0, to: vectors.count, by: Self.blockSize).flatMap { start in
            let rows = min(Self.blockSize, vectors.count - start)
            var cosines = [Double](repeating: 0, count: rows * vectors.count)
            units.withUnsafeBufferPointer { units in
                cblas_dgemm(
                    CblasRowMajor, CblasNoTrans, CblasTrans,
                    Int32(rows), Int32(vectors.count), Int32(dimension),
                    1, units.baseAddress! + start * dimension, Int32(dimension),
                    units.baseAddress!, Int32(dimension),
                    0, &cosines, Int32(vectors.count)
                )
            }
            
            return (0..<rows).map { row in
                let own = start + row
                
                return places(in: cosines[row * vectors.count..<(row + 1) * vectors.count], but: own, count: count, threshold: threshold)
                    .map { place in (place: place, cosine: vectorMath.cosine(vectors[own], vectors[place])) }
                    .filter { hit in hit.cosine >= threshold }
            }
        }
    }
    
    // MARK: - Private
    private func places(in cosines: ArraySlice<Double>, but own: Int, count: Int, threshold: Double) -> [Int] {
        var greatest = [Double](repeating: threshold, count: count)
        
        for (place, cosine) in cosines.enumerated() where place != own && cosine > greatest[count - 1] {
            greatest[count - 1] = cosine
            greatest.sort(by: >)
        }
        
        return cosines.enumerated()
            .filter { place, cosine in place != own && cosine >= greatest[count - 1] - Self.margin }
            .map(\.offset)
    }
}
