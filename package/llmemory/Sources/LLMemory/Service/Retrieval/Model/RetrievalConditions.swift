//
//  RetrievalConditions.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// What was asked of an answer besides its text. A search has all but `kind`, the notes related to a text have `kind`
/// when the walk was held to one, and the neighbors of a note have `limit`.
public struct RetrievalConditions: Codable, Equatable, Sendable {
    enum CodingKeys: String, CodingKey {
        case limit, expand, tags, kind
        case excludeTags = "exclude_tags"
        case includeStale = "include_stale"
    }
    
    // MARK: - Property
    public let limit: Int?
    public let expand: Int?
    public let tags: [String]?
    public let excludeTags: [String]?
    public let includeStale: Bool?
    public let kind: String?
    
    // MARK: - Initializer
    init(
        limit: Int? = nil,
        expand: Int? = nil,
        tags: [String]? = nil,
        excludeTags: [String]? = nil,
        includeStale: Bool? = nil,
        kind: String? = nil
    ) {
        self.limit = limit
        self.expand = expand
        self.tags = tags
        self.excludeTags = excludeTags
        self.includeStale = includeStale
        self.kind = kind
    }
    
    // MARK: - Public
    // MARK: - Private
}
