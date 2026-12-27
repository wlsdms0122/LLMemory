//
//  TrashedNoteLookup.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Reads `cortex/.trash/`. Several trashed files can share one id, and a repeat carries a counter in its name. The most
/// recently trashed one wins, with the counter breaking ties. It depends only on the filesystem and markdown, so it is
/// not tied to restore.
struct TrashedNoteLookup {
    // MARK: - Property
    private let layout: BrainLayout
    
    private let noteFile = NoteFile()
    
    // MARK: - Initializer
    init(layout: BrainLayout) {
        self.layout = layout
    }
    
    // MARK: - Public
    func trashName(_ url: URL) -> (nid: String, counter: Int) {
        let stem = url.deletingPathExtension().lastPathComponent
        
        if let last = stem.split(separator: ".").last, last.count < stem.count, let counter = Int(last) {
            return (String(stem.dropLast(last.count + 1)), counter)
        }
        
        return (stem, 0)
    }
    
    /// The trash mirrors the cortex layout, so the id comes from the whole path under `.trash/`. The file name alone
    /// would give only the last label of a dotted id.
    func trashStemId(_ url: URL) -> String {
        guard let relative = layout.relative(of: url) else { return trashName(url).nid }
        
        var labels = relative.split(separator: "/").map(String.init)
        
        guard labels.count > 2, labels[0] == "cortex", labels[1] == ".trash" else {
            return trashName(url).nid
        }
        
        labels[labels.count - 1] = trashName(url).nid
        
        return labels.dropFirst(2).joined(separator: ".")
    }
    
    func findTrashedFile(
        _ nid: String
    ) throws -> (url: URL, document: FrontmatterDocument, body: String)? {
        let fileManager = FileManager.default
        
        guard fileManager.fileExists(atPath: layout.trash.path) else { return nil }
        
        guard let iterator = fileManager.enumerator(
            at: layout.trash,
            includingPropertiesForKeys: nil
        )
        else {
            return nil
        }
        
        var best: (url: URL, document: FrontmatterDocument, body: String, key: (Int, Int))?
        var unreadable: [String] = []
        
        for case let url as URL in iterator {
            guard url.pathExtension == "md" else { continue }
            
            let document: FrontmatterDocument
            let body: String
            do {
                guard let read = try noteFile.readNoteIfPresent(at: url) else { continue }
                
                if let fault = read.faults.first { throw NoteUnreadable(path: url.path, reason: "\(fault)") }
                
                (document, body) = (read.document, read.body)
            } catch let error as NoteUnreadable {
                if trashStemId(url) == nid {
                    unreadable.append("\(url.lastPathComponent): \(error.reason)")
                }
                
                continue
            }
            
            guard trashStemId(url) == nid else { continue }
            
            let key = (document.trashedAt ?? 0, trashName(url).counter)
            
            if let best, key <= best.key { continue }
            
            best = (url, document, body, key)
        }
        
        if !unreadable.isEmpty {
            throw TrashError.unreadable(nid: nid, files: unreadable, matched: best != nil)
        }
        
        return best.map { found in (url: found.url, document: found.document, body: found.body) }
    }
    
    // MARK: - Private
}
