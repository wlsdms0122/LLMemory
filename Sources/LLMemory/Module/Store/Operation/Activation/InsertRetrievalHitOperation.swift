//
//  InsertRetrievalHitOperation.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import SQLiteKit

struct InsertRetrievalHitOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (Int, String, Int, String, SurfaceKind)
    let windowId: Int
    let noteId: String
    let surfacedAt: Int
    let command: String
    let kind: SurfaceKind
    
    // MARK: - Initializer
    init(windowId: Int, noteId: String, surfacedAt: Int, command: String, kind: SurfaceKind) {
        self.windowId = windowId
        self.noteId = noteId
        self.surfacedAt = surfacedAt
        self.command = command
        self.kind = kind
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: """
            INSERT INTO retrieval_hits (window_id, note_id, surfaced_at, cmd, surface_kind)
            VALUES (?, ?, ?, ?, ?)
            """, arguments: [windowId, noteId, surfacedAt, command, kind.rawValue])
    }
    
    // MARK: - Private
}
