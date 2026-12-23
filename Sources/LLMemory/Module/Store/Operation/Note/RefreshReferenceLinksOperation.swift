//
//  RefreshReferenceLinksOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLite

/// Records what a note cites, and links it both ways to whatever those markers address: the notes it cites, and the
/// notes that already cited it.
struct RefreshReferenceLinksOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, Set<String>, Int)
    let nid: String
    let markers: Set<String>
    let now: Int

    // MARK: - Initializer
    init(nid: String, markers: Set<String>, now: Int) {
        self.nid = nid
        self.markers = markers
        self.now = now
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM note_ref_markers WHERE src = ?", arguments: [nid])

        for marker in markers.sorted() {
            try db.execute(sql: """
                INSERT INTO note_ref_markers (src, marker, created_at) VALUES (?, ?, ?)
                """, arguments: [nid, marker, now])
        }

        try db.execute(
            sql: "DELETE FROM note_links WHERE src = ? AND kind = ?",
            arguments: [nid, LinkKind.reference.rawValue]
        )
        try db.execute(sql: """
            INSERT OR IGNORE INTO note_links (src, dst, kind, weight, created_at, last_activated_at)
            SELECT m.src, n.id, ?, 1.0, ?, ?
            FROM note_ref_markers m JOIN notes n ON n.id = m.marker
            WHERE m.src = ?
            """, arguments: [LinkKind.reference.rawValue, now, now, nid])
        try db.execute(sql: """
            INSERT OR IGNORE INTO note_links (src, dst, kind, weight, created_at, last_activated_at)
            SELECT m.src, ?, ?, 1.0, ?, ?
            FROM note_ref_markers m JOIN notes s ON s.id = m.src
            WHERE m.marker = ? AND m.src != ?
            """, arguments: [nid, LinkKind.reference.rawValue, now, now, nid, nid])
    }

    // MARK: - Private
}
