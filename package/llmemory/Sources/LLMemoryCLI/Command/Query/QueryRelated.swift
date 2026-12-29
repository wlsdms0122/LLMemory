//
//  QueryRelated.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct QueryRelated: AsyncParsableCommand {
    struct TagCount: Encodable {
        // MARK: - Property
        let tag: String
        let count: Int
        
        // MARK: - Initializer
        // MARK: - Public
        func encode(to encoder: Encoder) throws {
            var container = encoder.unkeyedContainer()
            
            try container.encode(tag)
            try container.encode(count)
        }
        
        // MARK: - Private
    }
    
    struct CooccurRow: Encodable {
        // MARK: - Property
        let a, b: String
        let count: Int
        
        // MARK: - Initializer
        // MARK: - Public
        func encode(to encoder: Encoder) throws {
            var container = encoder.unkeyedContainer()
            
            try container.encode(a)
            try container.encode(b)
            try container.encode(count)
        }
        
        // MARK: - Private
    }
    
    struct SimilarRow: Encodable {
        // MARK: - Property
        let id, title: String
        let summary: String?
        let section: String?
        let tags: [String]?
        let path: String?
        var body: String?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct LinkedRow: Encodable {
        // MARK: - Property
        let id, title: String
        let summary: String?
        let activation: Double
        let path: String?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct EntityHit: Encodable {
        enum CodingKeys: String, CodingKey {
            case entity, title, summary
            case noteId = "note_id"
            case lastSeenAt = "last_seen_at"
            case hitCount = "hit_count"
        }
        
        // MARK: - Property
        let entity, noteId: String
        let hitCount: Int
        let summary: String?
        let lastSeenAt: Int?
        let title: String?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct Output: Encodable {
        enum CodingKeys: String, CodingKey {
            case keywords, similar, linked, cooccur, degraded
            case vocabulary = "vocab"
            case topTags = "top_tags"
            case entityHints = "entity_hints"
            case entityHits = "entity_hits"
        }
        
        // MARK: - Property
        let keywords: [String]
        let similar: [SimilarRow]
        let linked: [LinkedRow]
        let entityHits: [EntityHit]
        let degraded: [String]?
        let topTags: [TagCount]?
        let cooccur: [CooccurRow]?
        let vocabulary: [String]?
        let entityHints: [String]?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "related",
        abstract: "What a free-form text brings to mind: similar notes, linked ones, entity hits.",
        discussion: """
            The place to start from when what is at hand is a text and not a word to
            look up. The text is the argument. Without one, JSON is read from --input
            or stdin.
            
            INPUT, as JSON
                text                  free-form input (preferred)
                user_input            concatenated when `text` is empty
                agent_output          concatenated when `text` is empty
                include_bodies        bool; inline note body for each similar
            
            ANSWER
                similar        notes that match the text, best first
                linked         notes their links lead to: nearer first, then by
                               `activation`, the sum of the links that lead there
            
            EXAMPLES
                llmemory query related "the build fails after an update" --home brain.llmemory
                echo '{"text":"the build fails after an update"}' \\
                    | llmemory query related --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var recording: RecordingOptions
    @OptionGroup var format: OutputFormat
    
    @Argument(help: "What is at hand, in any words. Reads JSON if omitted.")
    var text: String?
    
    @Option(name: .long, help: "Input JSON. Reads stdin if omitted.")
    var input: String?
    
    @Flag(name: .long, help: "Raise the data level: adds tags/path/last_seen, the top_tags/cooccur/vocab/entity_hints sections, and lifts row caps (same fields in plain and --json).")
    var verbose: Bool = false
    
    // MARK: - Initializer
    // MARK: - Public
    func validate() throws {
        if text != nil && input != nil { throw ValidationError("give the text or --input, not both") }
    }
    
    func run() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        guard let payload = try text.map({ text in ["text": text] }) ?? CommandInput().readJSON(input) else {
            FileHandle.standardError.write(Data("a text by itself is an argument: llmemory query related \"<text>\"\n".utf8))
            
            throw ExitCode(2)
        }
        
        var text = payload["text"] as? String ?? ""
        
        if text.isEmpty {
            let parts = [payload["user_input"] as? String, payload["agent_output"] as? String]
                .compactMap { part in part }
                .filter { part in !part.isEmpty }
            text = parts.joined(separator: "\n")
        }
        
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            FileHandle.standardError.write(
                "no text to go by; give it as the argument, or as `text` in the JSON\n".data(using: .utf8) ?? Data()
            )
            
            throw ExitCode(1)
        }
        
        let rawKind = payload["kind"] as? String
        let kind = try rawKind.map { raw in
            guard let kind = LinkKind(rawValue: raw) else {
                throw ValidationError(
                    """
                    unknown link kind: \(raw) \
                    (expected \(LinkKind.allCases.map(\.rawValue).sorted().joined(separator: " | ")))
                    """
                )
            }
            
            return kind
        }
        let includeBodies = (payload["include_bodies"] as? Bool) ?? false
        let result = try await brain.query.related(
            text: text,
            kind: kind,
            sessionId: global.session,
            includeBodies: includeBodies
        )
        let snapshot = result.snapshot
        let full = verbose
        let entityHits = full ? snapshot.entityHits[...] : snapshot.entityHits.prefix(10)
        let output = Output(
            keywords: snapshot.keywords,
            similar: snapshot.similar.map { note in
                SimilarRow(
                    id: note.id,
                    title: note.title,
                    summary: note.summary,
                    section: note.section,
                    tags: full ? note.tags : nil,
                    path: full ? NoteAddress.relativeFile(forId: note.id) : nil,
                    body: result.bodies[note.id]
                )
            },
            linked: snapshot.linked.map { note in
                LinkedRow(
                    id: note.id,
                    title: note.title,
                    summary: note.summary,
                    activation: note.activation,
                    path: full ? NoteAddress.relativeFile(forId: note.id) : nil
                )
            },
            entityHits: entityHits.map { hit in
                EntityHit(
                    entity: hit.entity,
                    noteId: hit.noteId,
                    hitCount: hit.hitCount,
                    summary: hit.summary,
                    lastSeenAt: full ? hit.lastSeenAt : nil,
                    title: full ? hit.title : nil
                )
            },
            degraded: snapshot.degraded.isEmpty ? nil : snapshot.degraded,
            topTags: full
                ? snapshot.topTags.map { tag in TagCount(tag: tag.0, count: tag.1) }
                : nil,
            cooccur: full
                ? snapshot.cooccur.map { pair in
                    CooccurRow(a: pair.0, b: pair.1, count: pair.2)
                }
                : nil,
            vocabulary: full ? snapshot.vocabulary : nil,
            entityHints: full ? snapshot.entityHints : nil
        )
        
        CommandOutput().render(output, json: format.json) { output in
            var blocks: [PlainBlock] = []
            
            if let degraded = output.degraded, !degraded.isEmpty {
                blocks.append(.section("DEGRADED: these parts failed, they are not empty"))
                
                for reason in degraded { blocks.append(.text("  " + reason)) }
            }
            
            if !output.similar.isEmpty {
                blocks.append(.section("similar (\(output.similar.count))"))
                blocks.append(
                    full
                        ? .table(
                            output.similar.map { row in
                                [
                                    row.id,
                                    row.title,
                                    (row.tags ?? []).joined(separator: ","),
                                    row.section ?? "",
                                    row.path ?? "",
                                    row.summary ?? ""
                                ]
                            },
                            headers: [
                                "id", "title", "tags", "section", "path", "summary"
                            ]
                        )
                        : .table(
                            output.similar.map { row in
                                [
                                    row.id,
                                    row.title,
                                    row.section ?? "",
                                    row.summary ?? ""
                                ]
                            },
                            headers: ["id", "title", "section", "summary"]
                        )
                )
                
                for row in output.similar where row.body != nil {
                    blocks.append(.section("body: \(row.id)"))
                    blocks.append(.text(row.body ?? ""))
                }
            }
            
            if !output.linked.isEmpty {
                blocks.append(.section("linked (\(output.linked.count))"))
                blocks.append(
                    full
                        ? .table(
                            output.linked.map { row in
                                [
                                    row.id,
                                    String(format: "%.2f", row.activation),
                                    row.title,
                                    row.path ?? "",
                                    row.summary ?? ""
                                ]
                            },
                            headers: [
                                "id", "activation", "title", "path", "summary"
                            ]
                        )
                        : .table(
                            output.linked.map { row in
                                [
                                    row.id,
                                    String(format: "%.2f", row.activation),
                                    row.title,
                                    row.summary ?? ""
                                ]
                            },
                            headers: ["id", "activation", "title", "summary"]
                        )
                )
            }
            
            if !output.keywords.isEmpty {
                blocks.append(.section("keywords"))
                blocks.append(.text("  " + output.keywords.joined(separator: ", ")))
            }
            
            if let topTags = output.topTags, !topTags.isEmpty {
                blocks.append(.section("top tags"))
                blocks.append(
                    .table(
                        topTags.map { tag in [tag.tag, String(tag.count)] },
                        headers: ["tag", "count"]
                    )
                )
            }
            
            if !output.entityHits.isEmpty {
                blocks.append(.section("entity hits (\(output.entityHits.count))"))
                blocks.append(
                    full
                        ? .table(
                            output.entityHits.map { hit in
                                [
                                    hit.entity,
                                    hit.noteId,
                                    String(hit.hitCount),
                                    hit.lastSeenAt.map { epoch in DayStamp().dayString(epoch) } ?? "-",
                                    hit.summary ?? ""
                                ]
                            },
                            headers: [
                                "entity", "note_id", "hits", "last_seen", "summary"
                            ]
                        )
                        : .table(
                            output.entityHits.map { hit in
                                [
                                    hit.entity,
                                    hit.noteId,
                                    String(hit.hitCount),
                                    hit.summary ?? ""
                                ]
                            },
                            headers: ["entity", "note_id", "hits", "summary"]
                        )
                )
            }
            
            if let hints = output.entityHints, !hints.isEmpty {
                blocks.append(.section("entity hints"))
                blocks.append(.text("  " + hints.joined(separator: ", ")))
            }
            
            if let cooccur = output.cooccur, !cooccur.isEmpty {
                blocks.append(.section("cooccur (\(cooccur.count))"))
                blocks.append(
                    .table(
                        cooccur.map { pair in [pair.a, pair.b, String(pair.count)] },
                        headers: ["a", "b", "count"]
                    )
                )
            }
            
            if let vocabulary = output.vocabulary, !vocabulary.isEmpty {
                blocks.append(.section("vocab (\(vocabulary.count))"))
                blocks.append(.text("  " + vocabulary.joined(separator: ", ")))
            }
            
            return blocks
        }
    }
    
    // MARK: - Private
}
