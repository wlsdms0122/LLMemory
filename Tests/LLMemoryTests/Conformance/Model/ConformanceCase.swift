//
//  ConformanceCase.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing

/// A case of LLMEMORY-1, as its file writes it. Times are seconds from the start of the case.
struct ConformanceCase: Decodable, Sendable, CustomTestStringConvertible {
    struct Event: Decodable, Sendable {
        // MARK: - Property
        let at: Int
        let session: String?
        let read: [String]?
        let show: [String]?
        let propose: [String]?
        let confidence: Double?
        let provenance: String?
        let withdraw: String?
        let assert: [String]?
        let kind: String?
        let merge: String?
        let split: String?
        let into: Into?
        let keep: Bool?
        let upkeep: Bool?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    /// One note, or several.
    struct Into: Decodable, Sendable {
        // MARK: - Property
        let ids: [String]
        
        // MARK: - Initializer
        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            
            ids = try (try? container.decode(String.self)).map { id in [id] } ?? container.decode([String].self)
        }
        
        // MARK: - Public
        // MARK: - Private
    }
    
    struct Expectation: Decodable, Sendable {
        // MARK: - Property
        let at: Int
        let pair: [String]
        let weight: Double
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    let note: String
    let parameters: [String: Double]?
    let events: [Event]
    let expect: [Expectation]
    
    var testDescription: String { note }
    
    /// Every note the case names.
    var noteIds: Set<String> {
        let named = events.flatMap { event in
            [event.read, event.show, event.propose, event.assert, event.merge.map { id in [id] }, event.split.map { id in [id] }]
                .compactMap { ids in ids }
                .flatMap { ids in ids }
        }
        let made = Set(events.filter { event in event.split != nil }.flatMap { event in event.into?.ids ?? [] })
        
        return Set(named + expect.flatMap(\.pair)).subtracting(made)
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
