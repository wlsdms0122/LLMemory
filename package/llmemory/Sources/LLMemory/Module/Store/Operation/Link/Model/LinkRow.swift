//
//  LinkRow.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

struct LinkRow: Sendable {
    // MARK: - Property
    let source: String
    let destination: String
    let kind: String
    /// The strength last set and when, or nil for a link that has none.
    let strength: Double?
    let strengthenedAt: Int?
    let createdAt: Int
    let provenance: String?
    
    // MARK: - Initializer
    init(
        source: String,
        destination: String,
        kind: String,
        strength: Double?,
        strengthenedAt: Int?,
        createdAt: Int,
        provenance: String?
    ) {
        self.source = source
        self.destination = destination
        self.kind = kind
        self.strength = strength
        self.strengthenedAt = strengthenedAt
        self.createdAt = createdAt
        self.provenance = provenance
    }
    
    init(_ row: Row) {
        self.init(
            source: row["src"],
            destination: row["dst"],
            kind: row["kind"],
            strength: row["strength"],
            strengthenedAt: row["strengthened_at"],
            createdAt: row["created_at"],
            provenance: row["provenance"]
        )
    }
    
    // MARK: - Public
    // MARK: - Private
}
