//
//  VectorMathError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import Accelerate

enum VectorMathError: Error, CustomStringConvertible {
    case eigenFailed(info: Int)

    var description: String {
        switch self {
        case .eigenFailed(let info):
            return "eigendecomposition failed (LAPACK dsyevd info=\(info))"
        }
    }
}
