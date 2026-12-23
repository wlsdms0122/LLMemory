//
//  ConformanceCase.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import Testing

/// A case of a spec, as its file writes it. Times are seconds from the start of the case.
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
        let give: [String: [String]]?
        let delete: String?
        let insist: Bool?
        let eager: String?
        let lazy: String?
        let recorded: Bool?
        let refused: Bool?
        let upkeep: Bool?
        let stale: String?
        let rename: String?
        let govern: String?
        let actions: [String]?
        let given: [String]?
        let parameters: [String: Double]?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    /// A note as a case about matching writes it whole.
    struct Note: Decodable, Sendable {
        // MARK: - Property
        let id: String
        let title: String
        let summary: String
        let text: String
        let terms: [String]?
        let governs: [String]?
        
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
    
    /// A pair and what it weighs, a walk and what it finds, a text and what it matches, or actions and what governs them.
    struct Expectation: Decodable, Sendable {
        struct Found: Decodable, Sendable {
            // MARK: - Property
            let note: String
            let activation: Double
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        // MARK: - Property
        let at: Int
        let pair: [String]?
        let weight: Double?
        let from: [String]?
        let hops: Int?
        let limit: Int?
        let kind: String?
        let answer: [Found]?
        let text: String?
        let related: String?
        let linked: String?
        let count: Int?
        let matches: [String]?
        let session: String?
        let take: [String]?
        let given: [String]?
        let governs: String?
        let governing: [String]?
        let refused: Bool?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    let note: String
    let parameters: [String: Double]?
    let notes: [Note]?
    let events: [Event]
    let expect: [Expectation]
    
    var testDescription: String { note }
    
    /// Every note the case names.
    var noteIds: Set<String> {
        let named = events.flatMap { event in
            [event.read, event.show, event.propose, event.assert, event.merge.map { id in [id] }, event.split.map { id in [id] }, event.rename.map { id in [id] },
             event.delete.map { id in [id] }, event.stale.map { id in [id] }, event.eager.map { id in [id] }, event.lazy.map { id in [id] }, event.govern.map { id in [id] }, event.give.map { give in Array(give.keys) }]
                .compactMap { ids in ids }
                .flatMap { ids in ids }
        }
        let made = Set(events.filter { event in event.refused != true && (event.split != nil || event.rename != nil) }.flatMap { event in event.into?.ids ?? [] })
        
        // A case that writes its notes whole has no others.
        guard notes == nil else { return [] }
        
        return Set(named + expect.flatMap { expectation in (expectation.pair ?? []) + (expectation.from ?? []) }).subtracting(made)
    }
    
    // MARK: - Initializer
    // MARK: - Public
    static func all(of spec: String) -> [ConformanceCase] {
        let folder = PackageSource().file("spec/\(spec)/cases")
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        
        return files
            .filter { file in file.pathExtension == "json" }
            .sorted { lhs, rhs in lhs.path < rhs.path }
            .map { file in try! JSONDecoder().decode(ConformanceCase.self, from: Data(contentsOf: file)) }
    }
    
    // MARK: - Private
}
