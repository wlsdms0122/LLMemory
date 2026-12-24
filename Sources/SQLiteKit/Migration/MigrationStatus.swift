//
//  MigrationStatus.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

public enum MigrationStatus: Sendable {
    /// The database stands at the last step.
    case current
    /// There are steps it has not taken.
    case pending
    /// It has taken steps this history does not know.
    case superseded
}
