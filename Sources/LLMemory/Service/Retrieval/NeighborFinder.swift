//
//  NeighborFinder.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The notes nearest to one note, by the words, the entities and the links the two share. What each counts for depends
/// on the two notes alone, or on a place in one order, and never on what else the note is linked to.
struct NeighborFinder: Sendable {
    // MARK: - Property
    /// How many of the notes that match its text count for matching it.
    private static let matchLimit = 30
    
    let keywords: any KeywordExtracting
    let tuning: RetrievalTuning
    let layout: BrainLayout
    
    private let noteFile = NoteFile()
    
    // MARK: - Initializer
    init(keywords: any KeywordExtracting, tuning: RetrievalTuning, layout: BrainLayout) {
        self.keywords = keywords
        self.tuning = tuning
        self.layout = layout
    }
    
    // MARK: - Public
    func neighbors(
        _ db: StoreTransaction,
        of noteId: String,
        limit: Int,
        at now: Int = Int(Date().timeIntervalSince1970)
    ) throws -> [NeighborScore] {
        guard limit >= 0 else { throw NeighborError.negativeLimit(limit) }
        guard let title = try FetchNoteAnchorOperation(nid: noteId).execute(db) else {
            throw NotesError.unknownIds([noteId])
        }
        
        let body = try noteFile.requireNote(at: layout.file(forId: noteId)).body
        let matches = try matches(db, of: noteId, text: "\(title)\n\(body)")
        let entities = try sharedEntities(db, of: noteId)
        let links = try links(db, of: noteId, at: now)
        let noteIds = Set(matches.keys).union(entities.keys).union(links.keys)
        
        return Array(
            try FetchFreshNoteHeadersOperation(noteIds: Array(noteIds)).execute(db)
                .map { header in
                    NeighborScore(
                        id: header.id,
                        title: header.title,
                        summary: header.summary,
                        fts: matches[header.id] ?? 0,
                        entity: entities[header.id] ?? 0,
                        link: links[header.id] ?? 0
                    )
                }
                .sorted { lhs, rhs in lhs.score != rhs.score ? lhs.score > rhs.score : lhs.id < rhs.id }
                .prefix(limit)
        )
    }
    
    // MARK: - Private
    /// From 1 for the note that matches the text best, less by the same step at each place after it.
    private func matches(_ db: StoreTransaction, of noteId: String, text: String) throws -> [String: Double] {
        // The note matches its own text, so one more is asked for.
        let others = try NoteSearcher(keywords: keywords, tuning: tuning)
            .search(db, query: text, limit: Self.matchLimit + 1)
            .filter { row in row.id != noteId }
            .prefix(Self.matchLimit)
        
        return Dictionary(uniqueKeysWithValues: others.enumerated().map { place, row in
            (row.id, Double(Self.matchLimit - place) / Double(Self.matchLimit))
        })
    }
    
    private func sharedEntities(_ db: StoreTransaction, of noteId: String) throws -> [String: Double] {
        let count = try FetchNoteEntitySetOperation(nid: noteId).execute(db).count
        guard count > 0 else { return [:] }
        
        let overlaps = try FetchEntityOverlapRowsOperation(nid: noteId).execute(db)
            .filter { row in row.intersection > 0 }
        
        return Dictionary(uniqueKeysWithValues: overlaps.map { row in
            (row.id, Double(row.intersection) / Double(count + row.size - row.intersection))
        })
    }
    
    private func links(_ db: StoreTransaction, of noteId: String, at now: Int) throws -> [String: Double] {
        let linked = try LinkExpander(plasticity: tuning.plasticity, siblingDiscount: tuning.siblingDiscount)
            .expand(db, from: [noteId], limit: .max, at: now)
        
        return Dictionary(uniqueKeysWithValues: linked.map { note in (note.id, note.activation) })
    }
}
