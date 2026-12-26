//
//  BlockKrylovSolver.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Accelerate
import Foundation

/// Finds the eigenvectors of a symmetric matrix with the eigenvalues greatest in magnitude, by the Rayleigh-Ritz method on
/// a block Krylov subspace. The subspace grows until every residual is within the tolerance.
///
/// What starts from one block holds no more copies of an equal eigenvalue than the block is wide, and small residuals do
/// not tell of a copy that is missing. So once they are small a new random block is added and grown for as long, until
/// that changes none of the eigenvalues. The whole space is the latest end, and the answer there is exact.
struct BlockKrylovSolver: Sendable {
    private struct Leading {
        /// Greatest in magnitude first.
        let values: [Double]
        /// The matrix times each eigenvector, one after another.
        let projection: [Double]
        let isConverged: Bool
    }
    
    // MARK: - Property
    /// How many products are made between two looks at the residuals.
    private static let stride = 4
    /// The largest residual, as a share of the greatest eigenvalue.
    private let tolerance: Double
    
    // MARK: - Initializer
    init(tolerance: Double = 1e-9) {
        self.tolerance = tolerance
    }
    
    // MARK: - Public
    /// The matrix times each of its `rank` leading eigenvectors, by row. The rows have the products with one another that
    /// the rows of the truncated singular value decomposition have. A row too short to be told from an error of the
    /// tolerance has no direction, and is given as zeros.
    func projection(of matrix: SymmetricMatrix, rank: Int) throws -> [Double] {
        let size = matrix.count
        let width = SymmetricMatrix.Lanes.scalarCount
        var generator = SplitMix64(seed: 1)
        // Each vector of the basis is `size` long, and `images` holds the matrix times each of them.
        var basis: [Double] = []
        var images: [Double] = []
        var next = randomBlock(size: size, &generator)
        var products = 0
        var productsNeeded = 0
        var settled: [Double]?
        
        while true {
            let start = basis.count / size
            
            for column in 0..<min(width, size - start) {
                extend(&basis, by: Array(next[column * size..<(column + 1) * size]), size: size, &generator)
            }
            
            let count = basis.count / size
            next = multiply(matrix, basis[start * size..<count * size])
            images += next[0..<(count - start) * size]
            products += 1
            
            let isWhole = count == size
            
            guard isWhole || (count >= rank + width && products >= productsNeeded && products.isMultiple(of: Self.stride))
            else {
                continue
            }
            
            let leading = try leading(rank, basis: basis, images: images, size: size)
            
            guard isWhole || leading.isConverged else { continue }
            
            if isWhole || settled.map({ settled in isSame(settled, leading.values) }) == true {
                return rows(of: leading, size: size, rank: rank)
            }
            
            settled = leading.values
            productsNeeded = products + max(products - productsNeeded, Self.stride)
            next = randomBlock(size: size, &generator)
        }
    }
    
    // MARK: - Private
    /// Adds what `vector` has outside the space of the basis, at length one. A vector with nothing outside it is replaced
    /// by a random one, so that eigenvalues that are equal are all found.
    private func extend(
        _ basis: inout [Double],
        by vector: [Double],
        size: Int,
        _ generator: inout SplitMix64
    ) {
        var vector = vector
        
        while true {
            let before = cblas_dnrm2(Int32(size), vector, 1)
            
            // Once leaves a rounding error as large as what was taken away. Twice is enough.
            for _ in 0..<2 where !basis.isEmpty {
                let count = Int32(basis.count / size)
                var parts = [Double](repeating: 0, count: Int(count))
                cblas_dgemv(CblasColMajor, CblasTrans, Int32(size), count, 1, basis, Int32(size), vector, 1, 0, &parts, 1)
                cblas_dgemv(CblasColMajor, CblasNoTrans, Int32(size), count, -1, basis, Int32(size), parts, 1, 1, &vector, 1)
            }
            
            let length = cblas_dnrm2(Int32(size), vector, 1)
            
            if length > before * 1e-10 {
                basis += vector.map { value in value / length }
                return
            }
            
            vector = (0..<size).map { _ in generator.nextUnit() }
        }
    }
    
    private func multiply(_ matrix: SymmetricMatrix, _ vectors: ArraySlice<Double>) -> [Double] {
        let size = matrix.count
        let count = vectors.count / size
        var block = [SymmetricMatrix.Lanes](repeating: .zero, count: size)
        
        for column in 0..<count {
            for row in 0..<size { block[row][column] = vectors[vectors.startIndex + column * size + row] }
        }
        
        let product = matrix.multiplied(by: block)
        
        return (0..<SymmetricMatrix.Lanes.scalarCount).flatMap { column in product.map { row in row[column] } }
    }
    
    /// The best the basis holds of the leading eigenvectors.
    private func leading(_ rank: Int, basis: [Double], images: [Double], size: Int) throws -> Leading {
        let count = basis.count / size
        let (rows, columns, leading) = (Int32(size), Int32(count), Int32(rank))
        var reduced = [Double](repeating: 0, count: count * count)
        cblas_dgemm(CblasColMajor, CblasTrans, CblasNoTrans, columns, columns, rows, 1, basis, rows, images, rows, 0, &reduced, columns)
        
        let all = try eigen(&reduced, count: count)
        let order = all.indices.sorted { lhs, rhs in abs(all[lhs]) > abs(all[rhs]) }.prefix(rank)
        let values = order.map { index in all[index] }
        let chosen = order.flatMap { index in reduced[index * count..<(index + 1) * count] }
        var projection = [Double](repeating: 0, count: size * rank)
        cblas_dgemm(CblasColMajor, CblasNoTrans, CblasNoTrans, rows, leading, columns, 1, images, rows, chosen, columns, 0, &projection, rows)
        
        var residuals = projection
        let scaled = chosen.enumerated().map { place, value in value * values[place / count] }
        cblas_dgemm(CblasColMajor, CblasNoTrans, CblasNoTrans, rows, leading, columns, -1, basis, rows, scaled, columns, 1, &residuals, rows)
        
        let isConverged = (0..<rank).allSatisfy { column in
            cblas_dnrm2(rows, Array(residuals[column * size..<(column + 1) * size]), 1) <= abs(values[0]) * tolerance
        }
        
        return Leading(values: values, projection: projection, isConverged: isConverged)
    }
    
    /// An eigenvalue is no farther from its estimate than the residual is long.
    private func isSame(_ lhs: [Double], _ rhs: [Double]) -> Bool {
        zip(lhs, rhs).allSatisfy { left, right in abs(abs(left) - abs(right)) <= 2 * tolerance * abs(rhs[0]) }
    }
    
    private func rows(of leading: Leading, size: Int, rank: Int) -> [Double] {
        let shortest = abs(leading.values[0]) * tolerance * Double(rank).squareRoot()
        
        return (0..<size).flatMap { row in
            let values = (0..<rank).map { column in leading.projection[column * size + row] }
            
            return cblas_dnrm2(Int32(rank), values, 1) > shortest ? values : [Double](repeating: 0, count: rank)
        }
    }
    
    private func randomBlock(size: Int, _ generator: inout SplitMix64) -> [Double] {
        (0..<size * SymmetricMatrix.Lanes.scalarCount).map { _ in generator.nextUnit() }
    }
    
    /// The eigenvalues, with the eigenvectors left in the columns of `matrix`.
    private func eigen(_ matrix: inout [Double], count: Int) throws -> [Double] {
        var jobz = Int8(UInt8(ascii: "V"))
        var uplo = Int8(UInt8(ascii: "U"))
        var order = __CLPK_integer(count)
        var leading = __CLPK_integer(count)
        var values = [Double](repeating: 0, count: count)
        var (workQuery, integerWorkQuery) = (Double(0), __CLPK_integer(0))
        var (workCount, integerWorkCount) = (__CLPK_integer(-1), __CLPK_integer(-1))
        var info = __CLPK_integer(0)
        dsyevd_(&jobz, &uplo, &order, &matrix, &leading, &values, &workQuery, &workCount, &integerWorkQuery, &integerWorkCount, &info)
        workCount = __CLPK_integer(workQuery)
        integerWorkCount = integerWorkQuery
        
        var work = [Double](repeating: 0, count: Int(workCount))
        var integerWork = [__CLPK_integer](repeating: 0, count: Int(integerWorkCount))
        dsyevd_(&jobz, &uplo, &order, &matrix, &leading, &values, &work, &workCount, &integerWork, &integerWorkCount, &info)
        
        guard info == 0 else { throw VectorMathError.eigenFailed(info: Int(info)) }
        
        return values
    }
}
