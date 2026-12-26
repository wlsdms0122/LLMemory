//
//  SymmetricMatrix.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import simd

/// A square matrix that is its own transpose, held as the entries of its upper half that are not zero.
struct SymmetricMatrix: Sendable {
    /// One row of a tall matrix of as many columns as the lanes.
    typealias Lanes = SIMD16<Double>
    
    // MARK: - Property
    let count: Int
    private(set) var starts = [0]
    private(set) var columns: [Int32] = []
    private(set) var values: [Double] = []
    
    // MARK: - Initializer
    /// `row` gives the entries of a row, in any order. Those left of the diagonal are passed over.
    init(count: Int, row: (Int) -> [(column: Int, value: Double)]) {
        self.count = count
        starts.reserveCapacity(count + 1)
        
        for index in 0..<count {
            for entry in row(index) where entry.column >= index && entry.value != 0 {
                columns.append(Int32(entry.column))
                values.append(entry.value)
            }
            
            starts.append(columns.count)
        }
    }
    
    // MARK: - Public
    func multiplied(by block: [Lanes]) -> [Lanes] {
        var product = [Lanes](repeating: .zero, count: count)
        
        product.withUnsafeMutableBufferPointer { product in
            block.withUnsafeBufferPointer { block in
                columns.withUnsafeBufferPointer { columns in
                    values.withUnsafeBufferPointer { values in
                        for row in 0..<count {
                            var sum = Lanes.zero
                            let own = block[row]
                            
                            for index in starts[row]..<starts[row + 1] {
                                let column = Int(columns[index])
                                let value = values[index]
                                
                                sum.addProduct(value, block[column])
                                
                                if column != row { product[column].addProduct(value, own) }
                            }
                            
                            product[row] += sum
                        }
                    }
                }
            }
        }
        
        return product
    }
    
    // MARK: - Private
}
