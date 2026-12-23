//
//  GenomeWriter.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The one way a gene value changes: the catalog decides whether the value is admissible, and the row and its
/// provenance event are written.
///
/// It writes into the caller's transaction, so a batch that is rejected later does not leave a gene changed.
struct GenomeWriter: Sendable {
    // MARK: - Property
    private let config: Config
    
    // MARK: - Initializer
    init(config: Config) {
        self.config = config
    }
    
    // MARK: - Public
    @discardableResult
    func set(
        _ db: StoreTransaction,
        geneId: String,
        value: Double,
        cause: String,
        detail: String? = nil,
        requireMutable: Bool = false,
        ts: Int
    ) throws -> (old: Double, new: Double) {
        if let rejection = Genes.rejection(geneId, value: value, requireMutable: requireMutable) {
            throw rejection
        }
        
        let old = try committed(db, gene: try declared(geneId))
        
        try SetGeneOperation(
            geneId: geneId,
            value: value,
            oldValue: old,
            cause: cause,
            detail: detail,
            ts: ts
        )
            .execute(db)
        
        return (old, value)
    }
    
    /// Drops this brain's value so the gene answers as its wild type again, and returns what it was.
    @discardableResult
    func reset(
        _ db: StoreTransaction,
        geneId: String,
        cause: String,
        ts: Int
    ) throws -> Double {
        let gene = try declared(geneId)
        let old = try committed(db, gene: gene)
        
        try ResetGeneOperation(
            geneId: geneId,
            oldValue: old,
            wildType: gene.wildType,
            cause: cause,
            ts: ts
        )
            .execute(db)
        
        return old
    }
    
    // MARK: - Private
    private func declared(_ geneId: String) throws -> Genes.Gene {
        guard let gene = Genes.gene(geneId) else { throw GenomeWriteError.unknownGene(geneId) }
        
        return gene
    }
    
    // The row rather than the cache: the caller may have written the gene earlier in this same transaction.
    private func committed(_ db: StoreTransaction, gene: Genes.Gene) throws -> Double {
        try FetchGeneValueOperation(geneId: gene.id).execute(db)
            ?? config.double(gene.id)
            ?? gene.wildType
    }
}
