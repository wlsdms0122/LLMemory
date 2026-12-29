//
//  Genes+Set.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/28/26.
//

@testable import LLMemory

extension Genes {
    /// Gives a brain a value past the door that holds it to the bounds of the gene.
    static func set(_ session: Session, _ id: String, value: Double) async throws {
        try await session.store.driver.connect().write { db in
            try SetGeneOperation(geneId: id, value: value, oldValue: value, cause: "test", detail: nil, at: 0).execute(db)
        }
        
        await session.context.reloadCommitted(session.store)
    }
}
