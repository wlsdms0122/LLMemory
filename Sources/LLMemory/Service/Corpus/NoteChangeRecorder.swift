//
//  NoteChangeRecorder.swift
//  LLMemory
//
//  Created by JSilver on 12/26/26.
//

import Foundation

/// Keeps when each note was made and when what it says last changed.
struct NoteChangeRecorder: Sendable {
    // MARK: - Property
    private let noteFile = NoteFile()
    
    // MARK: - Initializer
    // MARK: - Public
    /// Holds what a file says now against what the note said before. Returns whether that is something else.
    @discardableResult
    func record(
        _ db: StoreTransaction,
        noteId: String,
        file: URL,
        reading: NoteReading,
        change: NoteChange,
        at now: Int
    ) throws -> Bool {
        let saidHash = try noteFile.saidHash(of: reading)
        let known = try FetchNoteIdentityOperation(noteId: noteId).execute(db)
        
        guard known?.saidHash != saidHash else { return false }
        
        let changedAt = switch change {
        case .byHand: try handEditTime(of: file, since: known?.editedAt ?? 0, readAt: now)
        case .operation: now
        case .renaming: known?.editedAt ?? now
        }
        
        try SaveNoteIdentityOperation(
            NoteIdentity(
                id: noteId,
                createdAt: known?.createdAt ?? changedAt,
                editedAt: changedAt,
                saidHash: saidHash
            )
        )
            .execute(db)
        
        return true
    }
    
    /// Records what was changed by hand since the last reading, so that it is not taken for the work of the operation that
    /// is about to write the files.
    func recordHandEdits(_ db: StoreTransaction, _ brain: BrainContext, files: [URL], at now: Int) throws {
        for file in files {
            guard let noteId = brain.layout.id(ofFile: file),
                try NoteExistsOperation(nid: noteId).execute(db),
                let reading = try noteFile.readNoteIfPresent(at: file)
            else {
                continue
            }
            
            // The operation may leave the file as it is, and the index still holds what the note said before.
            if try record(db, noteId: noteId, file: file, reading: reading, change: .byHand, at: now) {
                try ForgetContentHashOperation(noteId: noteId).execute(db)
            }
        }
    }
    
    // MARK: - Private
    /// The time the file was written, unless it cannot be the time of this change: a file can be put back with an older
    /// time, or have one that is still to come.
    private func handEditTime(of file: URL, since editedAt: Int, readAt now: Int) throws -> Int {
        let writtenAt = try noteFile.writtenAt(file)
        
        return writtenAt >= editedAt && writtenAt <= now ? writtenAt : now
    }
}
