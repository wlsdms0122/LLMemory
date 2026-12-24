//
//  ReplaceNoteVectorsOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLiteKit

/// Replaces every stored vector, along with when and at what dimension they were built.
struct ReplaceNoteVectorsOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = ([String: [Float]], Int, Int)
    let vectors: [String: [Float]]
    let dimension: Int
    let builtAt: Int
    
    // MARK: - Initializer
    init(vectors: [String: [Float]], dimension: Int, builtAt: Int) {
        self.vectors = vectors
        self.dimension = dimension
        self.builtAt = builtAt
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_vectors")
        
        for (noteId, vector) in vectors {
            let blob = vector.withUnsafeBufferPointer { buffer in Data(buffer: buffer) }
            
            try db.execute(sql: """
                INSERT INTO note_vectors (note_id, dim, vec, built_at) VALUES (?, ?, ?, ?)
                """, arguments: [noteId, dimension, blob, builtAt])
        }
        
        for (key, value) in [(VectorMetaKey.builtAt, builtAt), (VectorMetaKey.dimension, dimension)] {
            try db.execute(sql: """
                INSERT INTO meta (key, value) VALUES (?, ?)
                ON CONFLICT(key) DO UPDATE SET value = excluded.value
                """, arguments: [key, String(value)])
        }
    }
    
    // MARK: - Private
}
