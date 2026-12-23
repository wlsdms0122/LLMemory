//
//  NeighborError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

enum NeighborError: Error, CustomStringConvertible {
    case negativeLimit(Int)
    
    var description: String {
        switch self {
        case let .negativeLimit(limit):
            return "cannot give fewer neighbors than none: \(limit)"
        }
    }
}
