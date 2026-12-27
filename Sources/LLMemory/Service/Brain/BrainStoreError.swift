//
//  BrainStoreError.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import enum SQLiteKit.SchemaDifference

/// Why a brain's database cannot be used, and the command that gets it there.
enum BrainStoreError: Error, CustomStringConvertible {
    case notInitialized(brainRoot: String)
    case dataDirectoryMissing(path: String)
    case outdated(brainRoot: String)
    case superseded(brainRoot: String)
    case schemaMismatch(brainRoot: String, differences: [SchemaDifference])
    
    // MARK: - Property
    var description: String {
        switch self {
        case let .notInitialized(brainRoot):
            return "brain not initialized at \(brainRoot): run 'llmemory init --home <path>' first"
        
        case let .dataDirectoryMissing(path):
            return "data dir missing: \(path)"
        
        case let .outdated(brainRoot):
            return "brain schema at \(brainRoot) is behind this binary: "
                + "run 'llmemory update --home <path>' to migrate it forward "
                + "(back up first with `sqlite3 data/memory.db \".backup backup.db\"`, which is "
                + "WAL-safe, a plain file copy misses un-checkpointed -wal content)."
        
        case let .superseded(brainRoot):
            return "brain at \(brainRoot) was migrated by a newer llmemory binary, so "
                + "this binary cannot read it safely. Upgrade the binary."
        
        case let .schemaMismatch(brainRoot, differences):
            let runbook = differences.contains(where: isLegacy)
                ? "This looks like a legacy v1 brain: run 'tool/migrate-legacy.sh <bundle>' "
                    + "(see document/MIGRATION.md); it backs up, rebuilds the canonical DB and "
                    + "carries the semantic layer over."
                : "Follow the schema-mismatch runbook: back up with `sqlite3 data/memory.db "
                    + "\".backup backup.db\"`, delete it, re-run 'init' + 'index build', then copy "
                    + "non-projection state back from the backup."
            
            return "brain schema shape mismatch at \(brainRoot): migrations cannot reconcile it "
                + "(IF NOT EXISTS DDL never alters existing tables):\n"
                + differences.map(\.description).joined(separator: "\n") + "\n"
                + runbook
        }
    }
    
    // MARK: - Initializer
    init(_ error: DBError, brainRoot: String) {
        switch error {
        case .databaseMissing:
            self = .notInitialized(brainRoot: brainRoot)
        
        case let .directoryMissing(path):
            self = .dataDirectoryMissing(path: path)
        
        case .migrationPending:
            self = .outdated(brainRoot: brainRoot)
        
        case .migrationSuperseded:
            self = .superseded(brainRoot: brainRoot)
        
        case let .schemaMismatch(differences):
            self = .schemaMismatch(brainRoot: brainRoot, differences: differences)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether the difference is a table or a column that only a legacy v1 brain still has.
    private func isLegacy(_ difference: SchemaDifference) -> Bool {
        switch difference {
        case let .tableUnexpected(table):
            return ["ruleset", "rule", "note_meta"].contains(table)
        
        case let .columnUnexpected(_, column):
            return ["file_mtime", "indexed_at", "source_checked_at"].contains(column)
        
        default:
            return false
        }
    }
}
