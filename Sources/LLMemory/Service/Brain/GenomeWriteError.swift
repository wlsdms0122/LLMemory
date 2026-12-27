//
//  GenomeWriteError.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Genome models and errors are top-level types with a domain prefix, so a caller can name them without naming the
/// service.
public enum GenomeWriteError: Error, CustomStringConvertible {
    case unknownGene(String)
    case outOfBounds(String, Double, Genes.Gene)
    case notInteger(String, Double)
    
    // MARK: - Property
    public var description: String {
        switch self {
        case let .unknownGene(id):
            return "unknown gene: '\(id)' (see `genome list` for the catalog)"
        
        case let .outOfBounds(id, value, gene):
            return "gene '\(id)' value \(value) is outside bounds [\(gene.min), \(gene.max)]"
        
        case let .notInteger(id, value):
            return "gene '\(id)' takes whole numbers, got \(value)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
