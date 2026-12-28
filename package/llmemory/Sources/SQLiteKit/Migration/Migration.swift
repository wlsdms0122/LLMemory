//
//  Migration.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

/// One step of a schema's history. A step that has shipped never changes; the next change is a new step.
public protocol Migration: Sendable {
    /// Where the step stands in the history, counted from 1.
    var version: Int { get }
    
    func migrate(_ database: Database) throws
}
