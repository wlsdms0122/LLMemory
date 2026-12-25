//
//  DeleteNoteRowOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

/// Takes away what the file of a note said, and leaves what no file gives back under its id.
struct DeleteNoteRowOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = String
    
    let nid: String
    
    // MARK: - Initializer
    init(nid: String) {
        self.nid = nid
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try DropNoteFTSOperation(noteId: nid).execute(db)
        try db.execute(sql: "DELETE FROM notes WHERE id = ?", arguments: [nid])
        try db.execute(
            // The `+` keeps SQLite from reading every link of the kind instead of the note's.
            sql: "DELETE FROM note_links WHERE (src = ? OR dst = ?) AND +kind = ?",
            arguments: [nid, nid, LinkKind.reference.rawValue]
        )
    }
    
    // MARK: - Private
}
