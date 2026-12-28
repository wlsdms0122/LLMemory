//
//  RetrievalServiceable.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// The associative read surface. Every member opens and closes its own unit of work, and `applyRecord` opens its own
/// write. Work a collaborator needs inside a scope it already holds belongs in the DB module as an operation, such as
/// `BuildFramingSnapshotOperation`.
protocol RetrievalServiceable: Sendable {
    func search(
        query: String,
        tags: [String],
        limit: Int,
        expand: Int,
        sessionId: SessionId?,
        includeStale: Bool,
        excludeTags: [String],
        raw: Bool
    ) async throws -> (rows: [SearchRow], extra: [ExpandedNote])
    
    func related(
        text: String,
        kind: LinkKind?,
        sessionId: SessionId?,
        includeBodies: Bool
    ) async throws -> RelatedResult
    
    func neighbors(
        id: String,
        limit: Int,
        sessionId: SessionId?
    ) async throws -> [NeighborScore]
    
    func entity(
        name: String?,
        limit: Int
    ) async throws -> [EntityHit]
    
    func retrievals(from time: Date) async throws -> [Retrieval]
    
    @discardableResult
    func applyRecord(_ record: RetrievalRecord?) async throws -> [String]
}
