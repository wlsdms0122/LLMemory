//
//  BootstrapScope.swift
//  LLMemory
//
//  Created by JSilver on 8/14/26.
//

import Foundation

/// Corpus access for init/update, after the migration and before the index rebuild. Tiers above get what seeding needs
/// without getting the connection. Removal lives here and not in the store because it also moves a file, which the
/// store knows nothing about.
public struct BootstrapScope {
    // MARK: - Property
    private let connection: StoreConnection
    private let context: BrainContext
    
    // MARK: - Initializer
    init(connection: StoreConnection, context: BrainContext) {
        self.connection = connection
        self.context = context
    }
    
    // MARK: - Public
    public func seededNoteIds() throws -> [String] {
        try connection.read { database in
            try FetchSeededNoteIdsOperation().execute(database)
        }
    }
    
    /// Commit the row removal before moving the file. In the reverse order, a failed commit would leave the catalog
    /// holding a note whose file is in the trash, and no rollback brings the file back. In this order, a failed move
    /// leaves a file the catalog forgot, and the index build later in this bootstrap restores it.
    @discardableResult
    public func removeNote(
        id: String,
        file: URL,
        flagReason: String,
        trashReason: String,
        now: Int
    ) throws -> URL? {
        try connection.write { database in
            try RemoveNoteRowsOperation(nid: id, flagReason: flagReason, now: now)
                .execute(database)
        }
        
        return try Trash(layout: context.layout).file(file, reason: trashReason, now: now)
    }
    
    // MARK: - Private
}
