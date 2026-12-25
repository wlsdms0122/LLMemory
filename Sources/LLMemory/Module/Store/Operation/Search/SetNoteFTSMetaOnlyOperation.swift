//
//  SetNoteFTSMetaOnlyOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

struct SetNoteFTSMetaOnlyOperation: StoreOperation {
    // MARK: - Property
    typealias Parameter = (String, String, String?)
    let nid: String
    let title: String
    let summary: String?

    // MARK: - Initializer
    init(nid: String, title: String, summary: String?) {
        self.nid = nid
        self.title = title
        self.summary = summary
    }

    // MARK: - Public
    func execute(_ db: Database) throws {
        try DropNoteFTSOperation(noteId: nid).execute(db)
        try IndexNoteFTSOperation(noteId: nid, title: title, summary: summary ?? "", body: "", sections: [])
            .execute(db)
    }

    // MARK: - Private
}
