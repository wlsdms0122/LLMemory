//
//  ConsolidateCandidates.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct ConsolidateCandidates: AsyncParsableCommand {
    struct SectionSketch: Encodable {
        enum CodingKeys: String, CodingKey {
            case path, title
            case wordCount = "word_count"
        }
        
        // MARK: - Property
        let path, title: String
        let wordCount: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct SplitItem: Encodable {
        enum CodingKeys: String, CodingKey {
            case id, title, sections, reason, dismissals
            case wordCount = "word_count"
            case sectionCount = "section_count"
            case tagCount = "tag_count"
        }
        
        // MARK: - Property
        let id, title: String
        let reason: String
        let dismissals: [PastDismissal]?
        let wordCount, sectionCount, tagCount: Int?
        let sections: [SectionSketch]?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct CostlyItem: Encodable {
        enum CodingKeys: String, CodingKey {
            case id, title, share, reason, dismissals
            case wordCount = "word_count"
            case sectionCount = "section_count"
            case wordsPerDay = "words_per_day"
            case wordsPerOpening = "words_per_opening"
        }
        
        // MARK: - Property
        let id, title: String
        let wordsPerDay, wordsPerOpening, share: Double
        let reason: String
        let dismissals: [PastDismissal]?
        let wordCount, sectionCount: Int?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct FlaggedItem: Encodable {
        enum CodingKeys: String, CodingKey {
            case id, reason, title, summary
            case createdAt = "created_at"
        }
        
        // MARK: - Property
        let id: String
        let reason: String?
        let title: String
        let summary: String?
        let createdAt: Int?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct ClusterItem: Encodable {
        struct Member: Encodable {
            // MARK: - Property
            let id, title: String
            let summary: String?
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        struct Edge: Encodable {
            // MARK: - Property
            let a, b: String
            let fts, entity, link: Double
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        // MARK: - Property
        let size: Int
        let members: [Member]
        let edges: [Edge]?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct MissingEdgeItem: Encodable {
        struct Member: Encodable {
            // MARK: - Property
            let id, title: String
            let summary: String?
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        // MARK: - Property
        let a: Member
        let b: Member
        let score: Double
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct NearDuplicateItem: Encodable {
        struct Member: Encodable {
            // MARK: - Property
            let id, title: String
            let summary: String?
            
            // MARK: - Initializer
            // MARK: - Public
            // MARK: - Private
        }
        
        // MARK: - Property
        let a: Member
        let b: Member
        let jaccard, containment: Double
        let fts, entity, link: Double?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    enum KindOutput: Encodable {
        case split([SplitItem])
        case costly([CostlyItem])
        case reconsolidate([FlaggedItem])
        case ripple([FlaggedItem])
        case clusters([ClusterItem])
        case missingEdge([MissingEdgeItem])
        case nearDuplicate([NearDuplicateItem])
        
        var count: Int {
            switch self {
            case let .split(items):
                return items.count
            
            case let .costly(items):
                return items.count
            
            case let .reconsolidate(items):
                return items.count
            
            case let .ripple(items):
                return items.count
            
            case let .clusters(items):
                return items.count
            
            case let .missingEdge(items):
                return items.count
            
            case let .nearDuplicate(items):
                return items.count
            }
        }
        
        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            
            switch self {
            case let .split(items):
                try container.encode(items)
            
            case let .costly(items):
                try container.encode(items)
            
            case let .reconsolidate(items):
                try container.encode(items)
            
            case let .ripple(items):
                try container.encode(items)
            
            case let .clusters(items):
                try container.encode(items)
            
            case let .missingEdge(items):
                try container.encode(items)
            
            case let .nearDuplicate(items):
                try container.encode(items)
            }
        }
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "candidates",
        abstract: "What may be worth merging, splitting, linking or shortening, and how to judge it.",
        discussion: """
            What may be worth restructuring, worked out from the notes and their use.
            A row is a question: open the notes before you answer it. No language
            model takes part, so the judgment is yours.
            
            RETRIEVAL
                near_duplicate
                    Two notes of mostly the same words. If they state the same fact,
                    `merge_notes`. A form that several notes follow is no duplicate.
                clusters
                    A few notes joined by links or entities, and joined to no others.
                    Merge the ones that state one fact. Being related is no reason.
                missing_edge
                    A note that no link joins to any other, and one of like words.
                    If work on the one needs the other, `propose_link`. If a search in
                    other words would miss one, `add_retrieval_terms`. Being alike is
                    reason for neither.
            
            STRUCTURAL
                split
                    A long note of many sections and tags. If different questions lead
                    to different sections, `split_note`, and let the parts name each
                    other. A note that is read as a whole stays whole.
                costly
                    The notes that gave back the most words when they were opened, by
                    what they give back a day. A reader that kept only some lines of
                    an answer read less than is counted, so look first at how the note
                    is opened. Shorten what no longer matters with `patch_section`, or
                    divide it.
                reconsolidate
                    A note that was flagged for another look. The reason says why.
                ripple
                    A note that points to one that was changed, moved or taken away.
                    Mend what it says of that note.
            
                aggregates: all, retrieval, structural
            
            CLOSE what you looked at and keep, or it is asked again
                split, costly      `dismiss_candidate`, with the reason
                    `split` asks to divide the note. `costly`, and the warning
                    `note-oversized`, ask to divide or shorten it. So keeping a
                    note as long as it is closes all three by dismissing `costly`,
                    and keeping it in one piece closes `split` alone. What was
                    decided before is told where the question comes back.
                reconsolidate      `resolve_flag`, and also after mending the note
                ripple             `resolve_flag`, where its kind is `stale_ref`
                The others cannot be closed. They go when the notes change.
            
            ONE ROUND of looking after a brain, what misleads most first
                1. `query lint --severity error`. Mend every one.
                2. `query list --stale` and `query list --source-stale`: notes that
                   were doubted, or whose source changed. Look at what the note speaks
                   of, mend the note, and then `revalidate` or `rebase_source`.
                3. The candidates here.
                4. `query lint` for the warnings.
            
                Change what a note says only after seeing that it is so. When you cannot
                tell, leave the note as it is, or `invalidate` it with your doubt.
                A merge, a split and a deletion take something away, so do no more than
                five in a round. After these, and after a section is replaced or
                removed, see that what still holds is kept in a note.
                Style alone is no reason to edit.
            
            EXAMPLES
                llmemory consolidate candidates --kind split --home brain.llmemory
                llmemory consolidate candidates --kind all --limit 5 --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    @Option(name: .long, help: "Candidate kind, one of those above.")
    var kind: String
    
    @Option(name: .long, help: "Max rows per kind (default 20).")
    var limit: Int = 20
    
    @Flag(name: .long, help: "Raise the data level: adds per-item diagnostics (word/section counts, sketches, timestamps, cluster edges, score components), with the same fields in plain and --json.")
    var verbose: Bool = false
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        let validKinds = brain.query.candidateValidKinds + ["all", "retrieval", "structural"]
        
        if !Set(validKinds).contains(kind) {
            let choices = validKinds.map { choice in "'\(choice)'" }.joined(separator: ", ")
            
            throw ValidationError(
                "argument --kind: invalid choice: '\(kind)' (choose from \(choices))"
            )
        }
        
        let kinds: [String]
        let groupMode: Bool
        
        switch kind {
        case "all":
            kinds = brain.query.candidateValidKinds
            groupMode = true
        
        case "retrieval":
            kinds = brain.query.candidateRetrievalKinds
            groupMode = true
        
        case "structural":
            kinds = brain.query.candidateStructuralKinds
            groupMode = true
        
        default:
            kinds = [kind]
            groupMode = false
        }
        
        let batches = try await brain.query.candidates(kinds: kinds, limit: limit)
        let result: [String: KindOutput] = batches.mapValues { batch in
            mapBatch(batch, full: verbose)
        }
        
        if format.json {
            if groupMode {
                JSONOutput().emit(result)
            } else if let batch = result[kind] {
                JSONOutput().emit(batch)
            } else {
                JSONOutput().emit([SplitItem]())
            }
            
            return
        }
        
        var blocks: [PlainBlock] = []
        
        for kind in kinds {
            guard let batch = result[kind] else { continue }
            
            blocks.append(.section("\(kind) (\(batch.count))"))
            blocks.append(itemTable(batch))
        }
        
        PlainOutput().render(blocks)
    }
    
    // MARK: - Private
    /// A table with a last column for what was decided before, where any row has it.
    private func dismissible(_ rows: [(cells: [String], dismissals: [PastDismissal]?)], headers: [String]) -> PlainBlock {
        guard rows.contains(where: { row in row.dismissals != nil }) else {
            return .table(rows.map(\.cells), headers: headers)
        }
        
        return .table(
            rows.map { row in row.cells + [PastDismissalCell().text(row.dismissals ?? [])] },
            headers: headers + [PastDismissalCell.header]
        )
    }
    
    private func itemTable(_ batch: KindOutput) -> PlainBlock {
        switch batch {
        case let .split(items):
            if items.contains(where: { item in item.wordCount != nil }) {
                return dismissible(
                    items.map { item in
                        (
                            [
                                item.id,
                                String(item.wordCount ?? 0),
                                String(item.sectionCount ?? 0),
                                String(item.tagCount ?? 0),
                                item.reason,
                                item.title,
                                (item.sections ?? [])
                                    .map { section in "\(section.path)(\(section.wordCount))" }
                                    .joined(separator: " | ")
                            ],
                            item.dismissals
                        )
                    },
                    headers: [
                        "id", "words", "sections", "tags", "reason", "title", "sketch"
                    ]
                )
            }
            
            return dismissible(
                items.map { item in ([item.id, item.reason, item.title], item.dismissals) },
                headers: ["id", "reason", "title"]
            )
        
        case let .costly(items):
            let isFull = items.contains { item in item.wordCount != nil }
            
            return dismissible(
                items.map { item in
                    (
                        [
                            item.id,
                            String(format: "%.0f", item.wordsPerDay),
                            String(format: "%.0f", item.wordsPerOpening),
                            item.reason,
                            item.title
                        ] + (isFull ? [String(item.wordCount ?? 0), String(item.sectionCount ?? 0)] : []),
                        item.dismissals
                    )
                },
                headers: ["id", "words/day", "words/opening", "reason", "title"] + (isFull ? ["words", "sections"] : [])
            )
        
        case let .reconsolidate(items), let .ripple(items):
            if items.contains(where: { item in item.createdAt != nil }) {
                return .table(
                    items.map { item in
                        [
                            item.id,
                            item.createdAt.map { epoch in DayStamp().dayString(epoch) } ?? "-",
                            item.reason ?? "",
                            item.title,
                            item.summary ?? ""
                        ]
                    },
                    headers: ["id", "flagged", "reason", "title", "summary"]
                )
            }
            
            return .table(
                items.map { item in
                    [item.id, item.reason ?? "", item.title, item.summary ?? ""]
                },
                headers: ["id", "reason", "title", "summary"]
            )
        
        case let .clusters(items):
            if items.contains(where: { item in item.edges != nil }) {
                return .table(
                    items.map { item in
                        [
                            String(item.size),
                            item.members.map(\.id).joined(separator: ", "),
                            (item.edges ?? [])
                                .map { edge in "\(edge.a)↔\(edge.b)" }
                                .joined(separator: ", ")
                        ]
                    },
                    headers: ["size", "members", "edges"]
                )
            }
            
            return .table(
                items.map { item in
                    [
                        String(item.size),
                        item.members.map(\.id).joined(separator: ", ")
                    ]
                },
                headers: ["size", "members"]
            )
        
        case let .missingEdge(items):
            return .table(
                items.map { item in
                    [item.a.id, item.b.id, String(format: "%.2f", item.score)]
                },
                headers: ["a", "b", "score"]
            )
        
        case let .nearDuplicate(items):
            if items.contains(where: { item in item.fts != nil }) {
                return .table(
                    items.map { item in
                        [
                            item.a.id,
                            item.b.id,
                            String(format: "%.2f", item.jaccard),
                            String(format: "%.2f", item.containment),
                            String(format: "%.2f", item.fts ?? 0),
                            String(format: "%.2f", item.entity ?? 0),
                            String(format: "%.2f", item.link ?? 0)
                        ]
                    },
                    headers: ["a", "b", "jaccard", "containment", "fts", "entity", "link"]
                )
            }
            
            return .table(
                items.map { item in
                    [
                        item.a.id,
                        item.b.id,
                        String(format: "%.2f", item.jaccard),
                        String(format: "%.2f", item.containment)
                    ]
                },
                headers: ["a", "b", "jaccard", "containment"]
            )
        }
    }
    
    private func mapBatch(_ batch: CandidateBatch, full: Bool) -> KindOutput {
        switch batch {
        case let .split(items):
            return .split(
                items.map { candidate in
                    SplitItem(
                        id: candidate.id,
                        title: candidate.title,
                        reason: candidate.reason,
                        dismissals: candidate.dismissals.isEmpty ? nil : candidate.dismissals,
                        wordCount: full ? candidate.wordCount : nil,
                        sectionCount: full ? candidate.sectionCount : nil,
                        tagCount: full ? candidate.tagCount : nil,
                        sections: full
                            ? candidate.sections.map { section in
                                SectionSketch(
                                    path: section.path,
                                    title: section.title,
                                    wordCount: section.wordCount
                                )
                            }
                            : nil
                    )
                }
            )
        
        case let .costly(items):
            return .costly(
                items.map { candidate in
                    CostlyItem(
                        id: candidate.id,
                        title: candidate.title,
                        wordsPerDay: candidate.wordsPerDay,
                        wordsPerOpening: candidate.wordsPerOpening,
                        share: candidate.share,
                        reason: candidate.reason,
                        dismissals: candidate.dismissals.isEmpty ? nil : candidate.dismissals,
                        wordCount: full ? candidate.wordCount : nil,
                        sectionCount: full ? candidate.sectionCount : nil
                    )
                }
            )
        
        case let .flagged(items):
            return .reconsolidate(
                items.map { candidate in
                    FlaggedItem(
                        id: candidate.id,
                        reason: candidate.reason,
                        title: candidate.title,
                        summary: candidate.summary,
                        createdAt: full ? candidate.createdAt : nil
                    )
                }
            )
        
        case let .clusters(items):
            return .clusters(
                items.map { cluster in
                    ClusterItem(
                        size: cluster.size,
                        members: cluster.members.map { member in
                            ClusterItem.Member(
                                id: member.id,
                                title: member.title,
                                summary: member.summary
                            )
                        },
                        edges: full
                            ? cluster.edges.map { edge in
                                ClusterItem.Edge(
                                    a: edge.first,
                                    b: edge.second,
                                    fts: edge.fts,
                                    entity: edge.entity,
                                    link: edge.link
                                )
                            }
                            : nil
                    )
                }
            )
        
        case let .missingEdge(items):
            return .missingEdge(
                items.map { edge in
                    MissingEdgeItem(
                        a: .init(
                            id: edge.first.id,
                            title: edge.first.title,
                            summary: edge.first.summary
                        ),
                        b: .init(
                            id: edge.second.id,
                            title: edge.second.title,
                            summary: edge.second.summary
                        ),
                        score: edge.score
                    )
                }
            )
        
        case let .nearDuplicate(items):
            return .nearDuplicate(
                items.map { duplicate in
                    NearDuplicateItem(
                        a: .init(
                            id: duplicate.first.id,
                            title: duplicate.first.title,
                            summary: duplicate.first.summary
                        ),
                        b: .init(
                            id: duplicate.second.id,
                            title: duplicate.second.title,
                            summary: duplicate.second.summary
                        ),
                        jaccard: duplicate.jaccard,
                        containment: duplicate.containment,
                        fts: full ? duplicate.fts : nil,
                        entity: full ? duplicate.entity : nil,
                        link: full ? duplicate.link : nil
                    )
                }
            )
        }
    }
}
