//
//  BootstrapScope.swift
//  LLMemory
//
//  Created by JSilver on 8/14/26.
//

import Foundation

// The one window where init/update touch the corpus: after the migration,
// before the index is rebuilt. It hands the tiers above the two things
// seeding needs — what the brain already recorded, and the way a note leaves
// — without the connection itself crossing the boundary.
//
// It sits with the brain rather than with the store because it is the seam,
// not the mechanism: the removal it offers is a row operation and a file
// move, and only this side knows the second half exists.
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

    // The rows go under the commit; the file moves after it. Reversed, a failing
    // commit would leave the catalog holding a note whose file is in the trash,
    // and no rollback can bring a moved file back. This way the worst case is a
    // file at an address the catalog forgot — which the index build at the end of
    // this same bootstrap puts back.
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
