//
//  SourceBaseline.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// What a note's source files looked like when the note was last taken to agree with them.
struct SourceBaseline: Sendable {
    // MARK: - Property
    private let fingerprint = SourceFingerprint()
    
    // MARK: - Initializer
    // MARK: - Public
    /// Takes the files as they are now as the baseline.
    func rebase(_ db: StoreTransaction, noteId: String, paths: [String]) throws {
        guard let sourceHash = fingerprint.computeFingerprint(paths),
            let declHash = fingerprint.computeDeclHash(paths)
        else {
            try DeleteNoteSourceOperation(noteId: noteId).execute(db)
            
            return
        }
        
        try SetNoteSourceOperation(noteId: noteId, sourceHash: sourceHash, declHash: declHash).execute(db)
    }
    
    /// Follows a changed declaration. While the note declares the same sources the baseline stays, so indexing a note
    /// never hides that its sources drifted.
    func follow(_ db: StoreTransaction, noteId: String, paths: [String]) throws {
        if let declHash = fingerprint.computeDeclHash(paths),
            try FetchSourceDeclHashOperation(noteId: noteId).execute(db) == declHash {
            return
        }
        
        try rebase(db, noteId: noteId, paths: paths)
    }
    
    // MARK: - Private
}
