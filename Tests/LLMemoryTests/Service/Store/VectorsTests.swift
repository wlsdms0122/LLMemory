//
//  VectorsTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Testing
import Foundation
import SQLiteKit
@testable import LLMemory
@Suite("Vectors Tests", .serialized)
struct VectorsTests {
    // MARK: - Property
    private let home: MemoryHome
    
    private let vectorMath = VectorMath()

    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a corpus too small to factorize is skipped rather than fitted to noise")
    func buildSkipsWithTooFewNotes() throws {
        // Given
        home.createNote(id: "vec-only1")
        
        // When
        let result = try build()
        
        // Then
        #expect(result.skipped)
    }
    
    @Test("a build produces the vectors and records what it built them from")
    func buildProducesVectorsAndMeta() throws {
        // Given
        for index in 0..<6 {
            home.createNote(id: "vec-n\(index)", tags: ["flow", index < 3 ? "groupa" : "groupb"],
                content: "## A\nshared body content number \(index)\n")
        }
        
        // When
        let result = try build()
        
        // Then
        #expect(!result.skipped)
        #expect(result.noteCount == 6)
        #expect(result.dim >= 1 && result.dim <= 5)
        
        let vectorCount = try home.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM note_vectors") ?? 0
        }
        
        #expect(vectorCount == 6)
        
        let row = try home.read { db in
            try Row.fetchOne(db, sql: "SELECT dim, vec FROM note_vectors LIMIT 1")
        }
        let dimension: Int = row?["dim"] ?? 0
        let blob: Data = row?["vec"] ?? Data()
        
        #expect(blob.count == dimension * 4)
        
        let builtAt = try home.read { db in
            try String.fetchOne(db, sql: "SELECT value FROM meta WHERE key = 'vectors.built_at'")
        }
        
        #expect(builtAt != nil)
    }
    
    @Test("a note is led to those that share its tags first")
    func expandFindsTagSiblings() throws {
        // Given
        for index in 0..<4 {
            home.createNote(id: "vec-a\(index)", tags: ["flow", "clusteralpha"],
                content: "## A\nalpha cluster body \(index)\n")
        }
        
        for index in 0..<4 {
            home.createNote(id: "vec-b\(index)", tags: ["flow", "clusterbeta"],
                content: "## A\nbeta cluster body \(index)\n")
        }
        
        _ = try build()
        
        // When
        let hits = try home.read { db in try VectorExpander().expand(StoreTransaction(db), from: ["vec-a0"], limit: 8) }
        
        // Then
        #expect(!hits.isEmpty)
        
        if let top = hits.first {
            #expect(top.id.hasPrefix("vec-a"))
        }
    }
    
    @Test("a note is led to one that is linked to the same note, though they share no tag")
    func expandFindsANoteWithTheSameNeighbor() throws {
        // Given
        for id in ["boat", "harbor", "lamp", "orchard"] { home.createNote(id: id, tags: [id]) }
        
        for id in ["boat", "orchard"] { try home.linkNotes(id, "lamp", kind: "cooccur") }
        
        _ = try build()
        
        // When
        let hits = try home.read { db in try VectorExpander().expand(StoreTransaction(db), from: ["boat"], limit: 1) }
        
        // Then
        #expect(hits.map(\.id) == ["orchard"])
    }
    
    @Test("with no vectors built, expansion returns nothing rather than falling back")
    func expandReturnsEmptyWhenNoVectors() throws {
        // Given
        home.createNote(id: "vec-x1")
        home.createNote(id: "vec-x2")
        
        // When
        let hits = try home.read { db in try VectorExpander().expand(StoreTransaction(db), from: ["vec-x1"], limit: 5) }
        
        // Then
        #expect(hits.isEmpty)
    }
    
    @Test("a pair counts by how much more it weighs than chance, and for nothing when it weighs less")
    func ppmiWeighsAgainstChance() {
        // When
        let ppmi = vectorMath.computePPMI([3, 1, 1, 3], n: 2)
        
        // Then
        #expect(zip(ppmi, [log(1.5), 0, 0, log(1.5)]).allSatisfy { value, expected in abs(value - expected) < 1e-12 }, "\(ppmi)")
    }
    
    @Test("the decomposition keeps the products of the rows, and a lower rank keeps its first columns")
    func decompositionKeepsProducts() throws {
        // Given
        let size = 4
        let matrix: [Double] = [
            1.0, 0.5, 0.1, 0.0,
            0.5, 1.0, 0.2, 0.1,
            0.1, 0.2, 1.0, 0.6,
            0.0, 0.1, 0.6, 1.0
        ]
        
        // When
        let full = try vectorMath.truncatedSVD(matrix, n: size, k: size)
        let truncated = try vectorMath.truncatedSVD(matrix, n: size, k: 2)
        
        // Then
        for left in 0..<size {
            for right in 0..<size {
                let product = (0..<size).map { index in full[left * size + index] * full[right * size + index] }.reduce(0, +)
                let expected = (0..<size).map { index in matrix[left * size + index] * matrix[right * size + index] }.reduce(0, +)
                
                #expect(abs(product - expected) < 1e-9)
            }
        }
        #expect(truncated == (0..<size).flatMap { row in full[(row * size)..<(row * size + 2)] })
    }
    
    @Test("a note that went stale after the vectors were built is not found")
    func expandLeavesOutStaleNotes() throws {
        // Given
        for id in ["boat", "harbor", "lamp", "orchard"] { home.createNote(id: id, tags: ["flow", "group"]) }
        _ = try build()
        try home.write { db in try SetNoteStaleOperation(nid: "harbor", stale: true).execute(db) }
        
        // When
        let hits = try home.read { db in try VectorExpander().expand(StoreTransaction(db), from: ["boat"], limit: 5) }
        
        // Then
        #expect(Set(hits.map(\.id)) == ["lamp", "orchard"])
    }
    
    @Test("when two candidates score the same, the cut is decided by id rather than by luck")
    func expandCutIsDeterministicOnCosineTies() throws {
        // Given
        let others = ["vt-n1", "vt-n2", "vt-n3", "vt-n4", "vt-n5", "vt-n6"]
        
        for noteId in ["vt-n0"] + others {
            home.createNote(id: noteId, tags: ["flow", "vtgroup"],
                content: "## A\ntie body \(noteId)\n")
        }
        
        let vector: [Float] = [0.6, 0.8, 0, 0]
        let blob = vector.withUnsafeBufferPointer { buffer in Data(buffer: buffer) }
        let now = home.now
                
        try home.write { db in
            for noteId in ["vt-n0"] + others {
                try db.execute(sql: """
                    INSERT INTO note_vectors (note_id, dim, vec, built_at)
                    VALUES (?, ?, ?, ?)
                    """, arguments: [noteId, vector.count, blob, now])
            }
        }
        
        // When
        let got = try home.read { db in try VectorExpander().expand(StoreTransaction(db), from: ["vt-n0"], limit: 3) }.map { hit in hit.id }
        
        // Then
        #expect(got == ["vt-n1", "vt-n2", "vt-n3"],
            "a cosine tie must cut by id ascending — got \(got)")
    }
    
    @Test("a stale note gets no vector")
    func buildLeavesOutStaleNotes() throws {
        // Given
        for id in ["boat", "harbor", "lamp"] { home.createNote(id: id, tags: ["flow", "group"]) }
        try home.write { db in try SetNoteStaleOperation(nid: "harbor", stale: true).execute(db) }
        
        // When
        let result = try build()
        
        // Then
        let ids = try home.read { db in try String.fetchAll(db, sql: "SELECT note_id FROM note_vectors ORDER BY note_id") }
        
        #expect(result.noteCount == 2)
        #expect(ids == ["boat", "lamp"])
    }
    
    // MARK: - Private
    private func build() throws -> VectorBuildResult {
        try home.write { db in
            try VectorIndexer(dimension: EnrichmentTuning(home.config).vectorDimension, plasticity: home.plasticity)
                .build(StoreTransaction(db))
        }
    }
}
