//
//  FamilyGraph.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

/// The notes there are and the links a family is read from.
struct FamilyGraph {
    // MARK: - Property
    let notes: [String]
    let siblings: [(source: String, destination: String)]
    /// A source cites its destination.
    let references: [(source: String, destination: String)]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
