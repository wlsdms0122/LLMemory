//
//  TermValidator.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// Decides which proposed retrieval terms may enter the search index: a term has to be specific enough to be a cue,
/// and searching for it has to find the note that claims it.
struct TermValidator: Sendable {
    // MARK: - Property
    /// Below this many notes a document frequency says nothing about how common a term is.
    private static let minCorpus = 8
    
    private let keywords: any KeywordExtracting
    private let stemmer = WordStemmer()
    private let roundtripTopK: Int
    private let documentFrequencyCeiling: Double
    
    // MARK: - Initializer
    init(keywords: any KeywordExtracting, tuning: EnrichmentTuning) {
        self.keywords = keywords
        self.roundtripTopK = tuning.roundtripTopK
        self.documentFrequencyCeiling = tuning.idfDFCeiling
    }
    
    // MARK: - Public
    /// Judges the pending terms, of every note unless `noteIds` narrows it.
    @discardableResult
    func validate(_ db: StoreTransaction, noteIds: [String]? = nil) throws -> TermValidationPass {
        let terms = try FetchRetrievalTermsOperation(status: .pending, noteIds: noteIds).execute(db)
        var pass = TermValidationPass()
        
        guard !terms.isEmpty else { return pass }
        
        let noteCount = try CountNotesOperation(stale: false).execute(db)
        let now = Int(Date().timeIntervalSince1970)
        var activatedNotes = Set<String>()
        
        for term in terms {
            switch try judge(db, term: term, noteCount: noteCount) {
            case .active:
                try SetRetrievalTermStatusOperation(term: term, status: .active, validatedAt: now).execute(db)
                
                pass.activated += 1
                activatedNotes.insert(term.noteId)
            
            case .pending:
                pass.stillPending += 1
            
            case let .rejected(reason):
                try SetRetrievalTermStatusOperation(
                    term: term,
                    status: .rejected,
                    rejectReason: reason.rawValue,
                    validatedAt: now
                )
                    .execute(db)
                
                pass.rejected += 1
                pass.rejectBreakdown[reason.rawValue, default: 0] += 1
            }
        }
        
        for noteId in activatedNotes {
            try SyncNoteEnrichOperation(noteId: noteId).execute(db)
        }
        
        return pass
    }
    
    /// Gives up on terms that stayed pending longer than `maxAgeSeconds`.
    @discardableResult
    func rejectStale(_ db: StoreTransaction, maxAgeSeconds: Int = 86400) throws -> Int {
        let now = Int(Date().timeIntervalSince1970)
        
        return try RejectPendingTermsOperation(
            createdUntil: now - maxAgeSeconds,
            rejectReason: TermRejection.unreachable.rawValue,
            validatedAt: now
        )
            .execute(db)
    }
    
    // MARK: - Private
    private func judge(_ db: StoreTransaction, term: RetrievalTerm, noteCount: Int) throws -> TermVerdict {
        let tokens = keywords.keywords(in: term.term, limit: 24)
        
        guard !tokens.isEmpty else { return .rejected(.malformed) }
        
        if term.kind == "alias",
            noteCount > 0,
            let verdict = try specificity(db, tokens: tokens, noteCount: noteCount) {
            return verdict
        }
        
        return try isReachable(db, term: term, tokens: tokens) ? .active : .pending
    }
    
    /// The verdict on a term that is unknown or too common, or nil for one worth searching.
    private func specificity(_ db: StoreTransaction, tokens: [String], noteCount: Int) throws -> TermVerdict? {
        var isKnown = false
        var isDistinctive = false
        
        for token in tokens {
            let frequency = try CountMatchingNotesOperation(match: .prefixes([stemmer.stem(of: token)])).execute(db)
            
            if frequency > 0 {
                isKnown = true
                
                if Double(frequency) / Double(noteCount) <= documentFrequencyCeiling { isDistinctive = true }
            } else if try TagExistsOperation(tag: token).execute(db)
                || EntityExistsOperation(entity: token).execute(db) {
                isKnown = true
                isDistinctive = true
            }
        }
        
        if !isKnown { return .pending }
        if !isDistinctive && noteCount >= Self.minCorpus { return .rejected(.common) }
        
        return nil
    }
    
    /// Whether searching for the term finds its note, once the note is indexed under it.
    private func isReachable(_ db: StoreTransaction, term: RetrievalTerm, tokens: [String]) throws -> Bool {
        let enrich = try FetchNoteFTSEnrichOperation(noteId: term.noteId).execute(db)
        let probe = enrich.isEmpty ? term.term : enrich + "\n" + term.term
        
        try SetNoteFTSEnrichOperation(noteId: term.noteId, enrich: probe).execute(db)
        
        defer { try? SetNoteFTSEnrichOperation(noteId: term.noteId, enrich: enrich).execute(db) }
        
        return try SearchNotesFTSOperation(match: .prefixes(stemmer.stems(of: tokens)), limit: roundtripTopK)
            .execute(db)
            .contains { hit in hit.id == term.noteId }
    }
}
