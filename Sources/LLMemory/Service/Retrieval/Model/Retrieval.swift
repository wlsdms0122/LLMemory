//
//  Retrieval.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

import Foundation

/// A retrieval as the record gives it back (LLMEMORY-9). A field that a retrieval of its kind or form does not have is
/// nil.
public struct Retrieval: Encodable, Sendable {
    /// A note of the retrieval, under the id it had then.
    public struct Note: Encodable, Sendable {
        // MARK: - Property
        public let note: String
        /// `matched`, `linked` or `vector`, of a note that was shown for a text.
        public let by: String?
        public let words: Int?
        /// The id it has now, or the last it had, when that is another.
        public let now: String?
        /// True when the note has ended, and nil otherwise.
        public let ended: Bool?
        
        // MARK: - Initializer
        init(_ row: RetrievalNoteRow) {
            let latestId = row.noteId ?? row.lastId ?? row.recordedId
            
            note = row.recordedId
            by = [RetrievalNoteRole.matched, .linked, .vector].contains { role in role.rawValue == row.role } ? row.role : nil
            words = row.words
            now = latestId == row.recordedId ? nil : latestId
            ended = row.noteId == nil ? true : nil
        }
        
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    public let at: Int
    public let session: String?
    public let kind: RetrievalKind
    
    public let text: String?
    public let expression: Bool?
    public let conditions: RetrievalConditions?
    public let of: Note?
    public let shown: [Note]?
    
    public let form: ReadingForm?
    public let parts: [String]?
    public let opened: [Note]?
    
    // MARK: - Initializer
    /// Nothing for a kind this build does not know.
    init?(_ row: RetrievalRow) {
        guard let request = RetrievalRequest(row) else { return nil }
        
        let notes = Dictionary(grouping: row.notes) { note in RetrievalNoteRole(rawValue: note.role) }
        let answer = row.notes.filter { note in note.role != RetrievalNoteRole.anchor.rawValue }.map(Note.init)
        
        at = row.at
        session = row.label
        kind = request.kind
        text = request.text
        expression = request.isExpression
        conditions = request.conditions
        of = notes[.anchor]?.first.map(Note.init)
        shown = request.kind == .read ? nil : answer
        form = request.form
        parts = request.parts
        opened = request.kind == .read ? answer : nil
    }
    
    // MARK: - Public
    // MARK: - Private
}
