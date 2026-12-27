//
//  GenomeWriteError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The genome surface vocabulary — flat top-level models with a domain
/// prefix (owner call: a caller must not need the service's name to spell
/// a return type). Errors are flat too, like CandidateError.
public enum GenomeWriteError: Error, CustomStringConvertible {
    case unknownGene(String)
    case outOfBounds(String, Double, Genes.Gene)
    case notInteger(String, Double)
    
    public var description: String {
        switch self {
        case let .unknownGene(id):
            return "unknown gene: '\(id)' — see `genome list` for the catalog"
        
        case let .outOfBounds(id, value, gene):
            return "gene '\(id)' value \(value) is outside bounds [\(gene.min), \(gene.max)]"
        
        case let .notInteger(id, value):
            return "gene '\(id)' takes whole numbers — got \(value)"
        }
    }
}
