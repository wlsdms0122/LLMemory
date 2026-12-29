//
//  ConformanceCase.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

/// A case of a spec, as its file writes it. Times are seconds from the start of the case.
struct ConformanceCase: Decodable, Sendable, CustomTestStringConvertible {
    struct Event: Decodable, Sendable {
        // MARK: - Property
        let at: Int
        let session: String?
        let read: [String]?
        let sections: [String]?
        let budget: Int?
        let contents: Bool?
        let frame: Bool?
        let show: [String]?
        let ask: String?
        let relate: String?
        let near: String?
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
        let write: String?
        let content: String?
        let base64: String?
        let written: Int?
        let remove: String?
        let reading: Reading?
        let faults: [Fault]?
        let strays: [String]?
        let set: String?
        let fields: [String: JSONValue?]?
        let reason: String?
        let dismiss: String?
        let finding: String?
        let message: String?
        let flags: [Flag]?
        let flag: String?
        let rebuild: Bool?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct Flag: Decodable, Equatable, Sendable {
        // MARK: - Property
        let kind: String
        let reason: String?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    /// A reading of every file, or of those at some paths.
    enum Reading: Decodable, Sendable {
        case all
        case some([String])
        
        // MARK: - Initializer
        init(from decoder: any Decoder) throws {
            let paths = try? decoder.singleValueContainer().decode([String].self)
            
            self = paths.map(Reading.some) ?? .all
        }
        
        // MARK: - Public
        // MARK: - Private
    }
    
    /// A path and the number of a line, written as a pair.
    struct Fault: Decodable, Equatable, Sendable {
        // MARK: - Property
        let path: String
        let line: Int
        
        // MARK: - Initializer
        init(path: String, line: Int) {
            self.path = path
            self.line = line
        }
        
        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            
            path = try container.decode(String.self)
            line = try container.decode(Int.self)
        }
        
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
        let tags: [String]?
        let terms: [String]?
        let entities: [String]?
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
    
    /// A pair and what it weighs, a walk and what it finds, a text and what it matches, a note and what is near it, actions and what governs them, or a note and what it says.
    struct Expectation: Decodable, Sendable {
        struct Found: Decodable, Sendable {
            // MARK: - Property
            let note: String
            let activation: Double
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        struct Near: Decodable, Sendable {
            // MARK: - Property
            let note: String
            let score: Double
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        struct Cost: Decodable, Sendable {
            enum CodingKeys: String, CodingKey {
                case note, share
                case wordsPerDay = "words_per_day"
                case wordsPerOpening = "words_per_opening"
            }
            
            // MARK: - Property
            let note: String
            let wordsPerDay: Double
            let wordsPerOpening: Double
            let share: Double
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        /// What a finding tells of a dismissal before it.
        struct Dismissal: Decodable, Equatable, Sendable {
            enum CodingKeys: String, CodingKey {
                case finding, reason, stands
                case wordCount = "word_count"
                case sectionCount = "section_count"
                case dismissedAt = "dismissed_at"
            }
            
            // MARK: - Property
            let finding: String
            let reason: String?
            let wordCount: Int?
            let sectionCount: Int?
            let dismissedAt: Int
            let stands: Bool
            
            // MARK: - Initializer
            init(_ dismissal: PastDismissal, from start: Int) {
                finding = dismissal.finding
                reason = dismissal.reason
                wordCount = dismissal.wordCount
                sectionCount = dismissal.sectionCount
                dismissedAt = dismissal.dismissedAt - start
                stands = dismissal.stands
            }
            
            // MARK: - Public
            // MARK: - Private
        }
        
        /// A retrieval as the record is to give it back, without its conditions.
        struct Retrieval: Decodable, Equatable, Sendable {
            struct Note: Decodable, Equatable, Sendable {
                // MARK: - Property
                let note: String
                let by: String?
                let words: Int?
                let now: String?
                let ended: Bool?
                
                // MARK: - Initializer
                init(_ note: LLMemory.Retrieval.Note) {
                    self.note = note.note
                    by = note.by
                    words = note.words
                    now = note.now
                    ended = note.ended
                }
                
                // MARK: - Public
                // MARK: - Private
            }
            
            // MARK: - Property
            let at: Int
            let session: String?
            let kind: String
            let text: String?
            let expression: Bool?
            let of: String?
            let shown: [Note]?
            let form: String?
            let parts: [String]?
            let opened: [Note]?
            
            // MARK: - Initializer
            init(_ retrieval: LLMemory.Retrieval, from start: Int) {
                at = retrieval.at - start
                session = retrieval.session
                kind = retrieval.kind.rawValue
                text = retrieval.text
                expression = retrieval.expression
                of = retrieval.of?.note
                shown = retrieval.shown?.map(Note.init)
                form = retrieval.form?.rawValue
                parts = retrieval.parts
                opened = retrieval.opened?.map(Note.init)
            }
            
            // MARK: - Public
            // MARK: - Private
        }
        
        // MARK: - Property
        let at: Int
        let dated: String?
        let created: Int?
        let edited: Int?
        let record: Int?
        let retrievals: [Retrieval]?
        let costs: [Cost]?
        let oversized: [String]?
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
        let near: String?
        let neighbors: [Near]?
        let matches: [String]?
        let session: String?
        let take: [String]?
        let given: [String]?
        let governs: String?
        let governing: [String]?
        let refused: Bool?
        let known: Bool?
        let notes: [String]?
        let note: String?
        let open: String?
        let says: [String: JSONValue?]?
        let about: String?
        let of: [String]?
        let closed: Bool?
        let offered: [String: [Dismissal]]?
        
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
            .filter { id in !events.contains { event in event.remove == "cortex/\(id).md" } }
        
        // A case that writes its notes whole has no others.
        guard notes == nil else { return [] }
        
        return Set(named + expect.flatMap { expectation in (expectation.pair ?? []) + (expectation.from ?? []) }).subtracting(made)
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// Stops the run where a spec has no case, since a test with no arguments passes.
    static func all(of spec: String) -> [ConformanceCase] {
        let folder = PackageSource().file("spec/\(spec)/cases")
        let files = try! FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { file in file.pathExtension == "json" }
        
        return try! #require(files.isEmpty ? nil : files, "no case in \(folder.path)")
            .sorted { lhs, rhs in lhs.path < rhs.path }
            .map { file in try! JSONDecoder().decode(ConformanceCase.self, from: Data(contentsOf: file)) }
    }
    
    // MARK: - Private
}
