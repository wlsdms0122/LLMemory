//
//  BlockKrylovSolverTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Testing
import Foundation
@testable import LLMemory

@Suite("BlockKrylovSolver Tests")
struct BlockKrylovSolverTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("with every eigenvector kept, the rows have the products of the matrix's own rows")
    func keepsProductsOfRows() throws {
        // Given
        let size = 40
        let matrix = random(size: size)
        let sut = BlockKrylovSolver()
        
        // When
        let projection = try sut.projection(of: symmetric(matrix), rank: size)
        
        // Then
        #expect(distance(products(projection, size: size), products(matrix.flatMap { row in row }, size: size)) < 1e-9)
    }
    
    @Test("eigenvalues that are equal are all found, though there are more of them than a block is wide")
    func findsEveryEqualEigenvalue() throws {
        // Given
        let heavy = 40
        let light = 360
        let size = 2 * (heavy + light)
        let sut = BlockKrylovSolver()
        
        // When
        let projection = try sut.projection(of: pairs(heavy: heavy, light: light), rank: 2 * heavy)
        
        // Then
        let lengths = (0..<size).map { row in length(projection, row: row, rank: 2 * heavy) }
        
        #expect(lengths[..<(2 * heavy)].allSatisfy { length in abs(length - 2) < 1e-6 })
        #expect(lengths[(2 * heavy)...].allSatisfy { length in length == 0 })
    }
    
    @Test("a row of zeros has no direction")
    func givesZerosForARowOfZeros() throws {
        // Given
        var matrix = random(size: 30)
        for index in matrix.indices { (matrix[7][index], matrix[index][7]) = (0, 0) }
        let sut = BlockKrylovSolver()
        
        // When
        let projection = try sut.projection(of: symmetric(matrix), rank: 5)
        
        // Then
        #expect(projection[7 * 5..<8 * 5].allSatisfy { value in value == 0 })
        #expect(length(projection, row: 6, rank: 5) > 0)
    }
    
    // MARK: - Private
    private func random(size: Int) -> [[Double]] {
        var generator = SplitMix64(seed: 7)
        var matrix = Array(repeating: [Double](repeating: 0, count: size), count: size)
        
        for row in 0..<size {
            for column in row..<size {
                let value = generator.nextUnit()
                (matrix[row][column], matrix[column][row]) = (value, value)
            }
        }
        
        return matrix
    }
    
    private func symmetric(_ matrix: [[Double]]) -> SymmetricMatrix {
        SymmetricMatrix(count: matrix.count) { row in
            matrix[row].enumerated().map { column, value in (column: column, value: value) }
        }
    }
    
    /// Notes in pairs that touch no other: the first `heavy` pairs weigh 2 and the rest 1.
    private func pairs(heavy: Int, light: Int) -> SymmetricMatrix {
        SymmetricMatrix(count: 2 * (heavy + light)) { row in [(column: row ^ 1, value: row < 2 * heavy ? 2 : 1)] }
    }
    
    private func products(_ rows: [Double], size: Int) -> [Double] {
        let width = rows.count / size
        
        return (0..<size).flatMap { left in
            (0..<size).map { right in
                (0..<width).reduce(0) { sum, index in sum + rows[left * width + index] * rows[right * width + index] }
            }
        }
    }
    
    private func distance(_ lhs: [Double], _ rhs: [Double]) -> Double {
        zip(lhs, rhs).map { left, right in abs(left - right) }.max() ?? 0
    }
    
    private func length(_ rows: [Double], row: Int, rank: Int) -> Double {
        rows[row * rank..<(row + 1) * rank].reduce(0) { sum, value in sum + value * value }.squareRoot()
    }
}
