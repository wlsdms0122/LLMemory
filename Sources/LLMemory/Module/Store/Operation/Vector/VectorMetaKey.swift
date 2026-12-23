//
//  VectorMetaKey.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// How the facts about the last vector build are spelled in the `meta` table.
enum VectorMetaKey {
    static let builtAt = "vectors.built_at"
    static let dimension = "vectors.dim"
}
