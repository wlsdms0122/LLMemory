//
//  BrainContext.swift
//  LLMemory
//
//  Created by JSilver on 8/10/26.
//

import Foundation

/// One brain apart from its database: file layout and genes. It is passed as a value in signatures,
/// never looked up from shared state, so a reader cannot be answered by another brain.
public struct BrainContext: Sendable {
    // MARK: - Property
    let layout: BrainLayout
    let genes: Genes
    
    var home: URL { layout.brainRoot }
    
    /// The cache that `genes` was built on.
    private let cache: ParameterCache
    
    // MARK: - Initializer
    init(home: String) {
        let cache = ParameterCache()
        
        self.cache = cache
        layout = BrainLayout(home: home)
        genes = Genes(cache: cache)
    }
    
    private init(layout: BrainLayout, genes: Genes, cache: ParameterCache) {
        self.layout = layout
        self.genes = genes
        self.cache = cache
    }
    
    // MARK: - Public
    /// Re-reads the cache from committed state. A failed read keeps the current values, which may be behind committed
    /// state but never ahead of it, so do not fall back to defaults.
    /// `notInitialized`, `outdated` and `superseded` are silent because a Session can be constructed before migration,
    /// and bootstrap reloads afterwards. Other failures go to stderr.
    func reloadCommitted(_ store: any StoreAccessible) async {
        do {
            try await store.read { db in try loadCommitted(db) }
        } catch BrainStoreError.notInitialized, BrainStoreError.outdated, BrainStoreError.superseded {
            return
        } catch {
            FileHandle.standardError.write(
                Data("llmemory: parameter cache is stale, reload failed: \(error)\n".utf8)
            )
        }
    }
    
    /// The file path for `nid`, or nil if the database has no such note. The path itself comes from the id.
    func notePath(_ db: StoreTransaction, _ nid: String) throws -> URL? {
        try NoteExistsOperation(nid: nid).execute(db) ? layout.file(forId: nid) : nil
    }
    
    /// The note id that a file's location gives. Throws `BrainLayoutError.notALiveNote` with the reason if the file is
    /// not an addressable live note or is below a symlinked folder.
    func requireNoteId(of file: URL) throws -> String {
        guard let noteId = layout.id(ofFile: file), !noteId.isEmpty else {
            throw BrainLayoutError.notALiveNote(
                path: layout.relative(of: file) ?? file.path,
                reason: layout.liveNoteRejection(of: file)
                    ?? layout.addressRejection(of: file)
                    ?? "not addressable"
            )
        }
        
        guard !layout.isBelowLink(file) else {
            throw BrainLayoutError.notALiveNote(
                path: layout.relative(of: file) ?? file.path,
                reason: "below a folder that is a symbolic link, which a reading does not enter"
            )
        }
        
        return noteId
    }
    
    /// A copy with one gene answered differently. It is a separate value so that only the work handed the copy sees the
    /// override.
    func shadowing(gene: String, value: Double) -> BrainContext {
        BrainContext(
            layout: layout,
            genes: genes.shadowing(gene, value),
            cache: cache
        )
    }
    
    /// This brain with the values that `db` has for its genes, which the cache has only after the commit.
    func asWritten(_ db: StoreTransaction) throws -> BrainContext {
        let values = try FetchGenomeValuesOperation().execute(db)
        
        return Genes.catalog.reduce(self) { brain, gene in
            brain.shadowing(gene: gene.id, value: genes.resolve(gene, stored: values[gene.id]).value)
        }
    }
    
    /// Swaps in the committed genome values. It takes the transaction because bootstrap has a connection but no store
    /// yet.
    func loadCommitted(_ db: StoreTransaction) throws {
        cache.warm(genes: try FetchGenomeValuesOperation().execute(db))
    }
    
    // MARK: - Private
}
