//
//  FetchInboundBlockersOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// The notes that hold a note from being deleted. One that is away is held by none.
struct FetchInboundBlockersOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (String, Int)
    let noteId: String
    let limit: Int
    
    // MARK: - Initializer
    init(noteId: String, limit: Int = 5) {
        self.noteId = noteId
        self.limit = limit
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> [String] {
        let directed = LinkKind.rawValues { kind in kind.blocksDelete && !kind.isUndirected }
        let symmetric = LinkKind.rawValues { kind in kind.blocksDelete && kind.isUndirected }
        let directedPlaceholders = directed.map { _ in "?" }.joined(separator: ",")
        let symmetricPlaceholders = symmetric.map { _ in "?" }.joined(separator: ",")
        var arguments: [ValueConvertible?] = [noteId]
        arguments.append(contentsOf: directed as [ValueConvertible?])
        arguments.append(contentsOf: [noteId, noteId, noteId] as [ValueConvertible?])
        arguments.append(contentsOf: symmetric as [ValueConvertible?])
        arguments.append(noteId)
        arguments.append(limit)
        
        return try String.fetchAll(db, sql: """
            SELECT other FROM (
              SELECT src AS other FROM note_links WHERE dst = ? AND kind IN (\(directedPlaceholders))
              UNION
              SELECT CASE WHEN src = ? THEN dst ELSE src END AS other FROM note_links
              WHERE (src = ? OR dst = ?) AND kind IN (\(symmetricPlaceholders))
            ) WHERE \(Policy.present("other", "?")) ORDER BY other LIMIT ?
            """, arguments: Arguments(arguments))
    }
    
    // MARK: - Private
}
