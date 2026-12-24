//
//  BrainCopy.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Foundation

/// A copy of a brain to try something on. It stays until it is removed.
struct BrainCopy {
    // MARK: - Property
    let home: URL
    
    // MARK: - Initializer
    /// It has to be made while nothing writes to the brain.
    init(of layout: BrainLayout) throws {
        // On the brain's own volume, where a copy shares what it does not change.
        home = try FileManager.default.url(
            for: .itemReplacementDirectory,
            in: .userDomainMask,
            appropriateFor: layout.brainRoot,
            create: true
        )
        
        do {
            try fill(from: layout)
        } catch {
            remove()
            
            throw error
        }
    }
    
    // MARK: - Public
    func remove() {
        try? FileManager.default.removeItem(at: home)
    }
    
    // MARK: - Private
    private func fill(from layout: BrainLayout) throws {
        let copy = BrainLayout(home: home.path)
        
        try FileManager.default.createDirectory(at: copy.dataDirectory, withIntermediateDirectories: false)
        // A link copied as a link would lead back to the brain.
        try clone(layout.cortexRoot.resolvingSymlinksInPath(), to: copy.cortexRoot)
        
        // The log goes first: what is moved from it into the database in between is then in both.
        for suffix in ["-wal", ""] {
            let file = URL(fileURLWithPath: layout.db.path + suffix)
            
            if suffix.isEmpty || FileManager.default.fileExists(atPath: file.path) {
                try clone(file, to: URL(fileURLWithPath: copy.db.path + suffix))
            }
        }
    }
    
    /// A clone of a whole folder is one call where the volume can do it, and a copy file by file elsewhere.
    private func clone(_ source: URL, to destination: URL) throws {
        guard clonefile(source.path, destination.path, 0) != 0 else { return }
        
        try FileManager.default.copyItem(at: source, to: destination)
    }
}
