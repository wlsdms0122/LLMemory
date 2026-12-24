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
    let src: String
    let dst: String
    let kind: String
    /// The strength last set and when, or nil for a link that has none.
    let strength: Double?
    let strengthenedAt: Int?
    let createdAt: Int
    let provenance: String?
    
    // MARK: - Initializer
    init(
        src: String,
        dst: String,
        kind: String,
        strength: Double?,
        strengthenedAt: Int?,
        createdAt: Int,
        provenance: String?
    ) {
        self.src = src
        self.dst = dst
        self.kind = kind
        self.strength = strength
        self.strengthenedAt = strengthenedAt
        self.createdAt = createdAt
        self.provenance = provenance
    }
    
    init(_ row: Row) {
        self.init(
            src: row["src"],
            dst: row["dst"],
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
