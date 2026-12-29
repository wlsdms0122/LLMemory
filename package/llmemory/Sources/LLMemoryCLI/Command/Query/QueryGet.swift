//
//  QueryGet.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct QueryGet: AsyncParsableCommand {
    struct Stats: Encodable {
        enum CodingKeys: String, CodingKey {
            case priority
            case hitCount = "hit_count"
            case createdAt = "created_at"
            case editedAt = "edited_at"
        }
        
        // MARK: - Property
        let hitCount: Int
        let priority: String
        let createdAt: Int?
        let editedAt: Int?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct Output: Encodable {
        // MARK: - Property
        let id: String
        let path: String
        let frontmatter: NoteFrontmatter
        let body: String
        var sections: [String]? = nil
        let stats: Stats
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct TocRow: Encodable {
        // MARK: - Property
        let section: String
        let words: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct TocOutput: Encodable {
        // MARK: - Property
        let id: String
        let path: String
        let toc: [TocRow]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct BudgetOutput: Encodable {
        enum CodingKeys: String, CodingKey {
            case id, path, frontmatter, body, truncated, stats
            case shownWords = "shown_words"
            case totalWords = "total_words"
            case shownSections = "shown_sections"
            case omittedSections = "omitted_sections"
            case truncatedWithin = "truncated_within"
        }
        
        // MARK: - Property
        let id: String
        let path: String
        let frontmatter: NoteFrontmatter
        let body: String
        let truncated: Bool
        let shownWords: Int
        let totalWords: Int
        let shownSections: [TocRow]
        let omittedSections: [TocRow]
        let truncatedWithin: String?
        let stats: Stats
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "get",
        abstract: "Fetch one or more notes by id: frontmatter, body, stats. Section-granular via --section/--toc.",
        discussion: """
            The way to read a note body, rather than reading cortex/ files
            directly: opening a note is what links and reading costs are learned
            from. It shows the file as it is now, while search and list answer from
            the last `index build`.
            
            Accepts multiple ids, each an argument or several in one with spaces
            between; notes are emitted in the order given.
            Unknown ids are reported on stderr and cause a non-zero exit,
            but the known notes are still emitted.
            
            SECTION-GRANULAR READS (--section and --budget of a single id)
                --toc          list the section paths + word counts of each note
                               without printing the body. The paths are what
                               --section (and ops like patch_section) accept.
                --section P    print only that section's subtree (heading
                               included). Repeatable. Path syntax is the ops
                               one: "## A > ### B"; unknown or ambiguous
                               paths fail loud.
                --budget W     word budget: print the preamble + whole top-level
                               sections until W words, then STOP at a section
                               boundary. The cut is never silent: a trailing
                               marker names every omitted section (with word
                               counts) and the exact command to read it. Never
                               cuts mid-section; a heading-free body ships whole.
            
            EXAMPLES
                llmemory query get principles --home brain.llmemory
                llmemory query get identity principles tone --home brain.llmemory
                llmemory query get skill-forge-send --toc --home brain.llmemory
                llmemory query get skill-forge-send --section '## GitHub (`service=github`)' --home brain.llmemory
                llmemory query get code-audit-llmemory-history --budget 800 --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var recording: RecordingOptions
    @OptionGroup var format: OutputFormat
    
    @Argument(
        help: "Note ids: an id is its address, so `a.b.c` is cortex/a/b/c.md.",
        transform: { argument in argument.split(whereSeparator: \.isWhitespace).map(String.init) }
    )
    private var idLists: [[String]]
    
    @Option(name: .long, help: "Section path to read (repeatable; single id only).")
    var section: [String] = []
    
    @Flag(name: .long, help: "List section paths + word counts instead of the body.")
    var toc: Bool = false
    
    @Option(name: .long, help: "Word budget: print whole top-level sections up to this many words, then stop with an explicit omitted-sections marker (single id only).")
    var budget: Int? = nil
    
    @Flag(name: .long, help: "Raise the data level: adds created/edited timestamps (same fields in plain and --json).")
    var verbose: Bool = false
    
    /// No id holds a space, and a shell that does not split a variable gives all of them as one argument.
    private var ids: [String] { idLists.flatMap { ids in ids } }
    
    // MARK: - Initializer
    // MARK: - Public
    func validate() throws {
        if ids.isEmpty { throw ValidationError("at least one note id required") }
        
        if (!section.isEmpty || budget != nil) && ids.count != 1 {
            throw ValidationError("--section and --budget address one note: pass a single id")
        }
        
        if [toc, !section.isEmpty, budget != nil].filter({ flag in flag }).count > 1 {
            throw ValidationError("--toc, --section and --budget are mutually exclusive")
        }
        
        if let budget, budget < 1 {
            throw ValidationError("--budget must be a positive word count")
        }
    }
    
    func run() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        if toc {
            try await runToc()
            
            return
        }
        
        if !section.isEmpty {
            try await runSections()
            
            return
        }
        
        if let budget {
            try await runBudget(budget)
            
            return
        }
        
        let (found, missing) = try await brain.query.get(
            ids: ids,
            sessionId: global.session
        )
        let outputs: [Output] = found.map { note in
            Output(
                id: note.id,
                path: note.path,
                frontmatter: note.frontmatter,
                body: note.body,
                stats: Stats(
                    hitCount: note.hitCount,
                    priority: note.priority,
                    createdAt: verbose ? note.createdAt : nil,
                    editedAt: verbose ? note.editedAt : nil
                )
            )
        }
        
        for id in missing {
            FileHandle.standardError.write(Data("unknown id: \(id)\n".utf8))
        }
        
        CommandOutput().render(outputs, json: format.json) { outputs in
            var blocks: [PlainBlock] = []
            
            for (index, output) in outputs.enumerated() {
                if index > 0 { blocks.append(.blank) }
                
                blocks.append(.keyValue(headerPairs(output)))
                blocks.append(.blank)
                blocks.append(.text(output.body))
            }
            
            return blocks
        }
        
        if !missing.isEmpty { throw ExitCode(1) }
    }
    
    // MARK: - Private
    private func runSections() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        let (note, slices) = try await brain.query.getSections(
            id: ids[0],
            sections: section,
            sessionId: global.session
        )
        let output = Output(
            id: note.id,
            path: note.path,
            frontmatter: note.frontmatter,
            body: slices.map { slice in slice.text }.joined(separator: "\n\n"),
            sections: slices.map { slice in slice.path },
            stats: Stats(
                hitCount: note.hitCount,
                priority: note.priority,
                createdAt: verbose ? note.createdAt : nil,
                editedAt: verbose ? note.editedAt : nil
            )
        )
        
        CommandOutput().render([output], json: format.json) { outputs in
            outputs.flatMap { output in
                [.keyValue(headerPairs(output)), .blank, .text(output.body)]
            }
        }
    }
    
    private func runBudget(_ budget: Int) async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        let (note, cut) = try await brain.query.getBudget(
            id: ids[0],
            budget: budget,
            sessionId: global.session
        )
        let output = BudgetOutput(
            id: note.id,
            path: note.path,
            frontmatter: note.frontmatter,
            body: cut.shown,
            truncated: cut.truncated,
            shownWords: cut.shownWords,
            totalWords: cut.totalWords,
            shownSections: cut.shownSections.map { entry in
                TocRow(section: entry.path, words: entry.words)
            },
            omittedSections: cut.omitted.map { entry in
                TocRow(section: entry.path, words: entry.words)
            },
            truncatedWithin: cut.truncatedWithin,
            stats: Stats(
                hitCount: note.hitCount,
                priority: note.priority,
                createdAt: verbose ? note.createdAt : nil,
                editedAt: verbose ? note.editedAt : nil
            )
        )
        
        CommandOutput().render([output], json: format.json) { _ in
            var blocks: [PlainBlock] = [
                .keyValue(
                    headerPairs(
                        Output(
                            id: output.id,
                            path: output.path,
                            frontmatter: output.frontmatter,
                            body: "",
                            stats: output.stats
                        )
                    )
                ),
                .blank,
                .text(output.body)
            ]
            
            if output.truncated {
                blocks.append(.blank)
                
                if let region = output.truncatedWithin {
                    blocks.append(
                        .text("[cut inside `\(region)`, at a line · \(output.shownWords)/\(output.totalWords) words shown]")
                    )
                } else {
                    blocks.append(
                        .text("[cut: \(output.shownSections.count)/\(output.shownSections.count + output.omittedSections.count) sections · \(output.shownWords)/\(output.totalWords) words shown]")
                    )
                }
                
                if !output.omittedSections.isEmpty {
                    let preview = output.omittedSections.prefix(10)
                        .map { entry in "  \(entry.section) (\(entry.words)w)" }
                    var listing = preview.joined(separator: "\n")
                    
                    if output.omittedSections.count > 10 {
                        listing += "\n  … +\(output.omittedSections.count - 10) more (all of them: --toc)"
                    }
                    
                    blocks.append(
                        .text("omitted sections (\(output.omittedSections.count)):\n" + listing)
                    )
                }
                
                var hops: [String] = []
                
                if let region = output.truncatedWithin, region != "(preamble)" {
                    hops.append(
                        "the whole of the cut section: llmemory query get \(output.id) --section '\(region)' --home \(global.home)"
                    )
                }
                
                if let first = output.omittedSections.first?.section {
                    hops.append(
                        "read on: llmemory query get \(output.id) --section '\(first)' --home \(global.home)"
                    )
                }
                
                hops.append("the sections: llmemory query get \(output.id) --toc --home \(global.home)")
                hops.append("the whole note: llmemory query get \(output.id) --home \(global.home)")
                blocks.append(.text(hops.joined(separator: "\n")))
            }
            
            return blocks
        }
    }
    
    private func runToc() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        var outputs: [TocOutput] = []
        var isWhole = true
        
        for id in ids {
            do {
                let (note, entries) = try await brain.query.toc(id: id, sessionId: global.session)
                
                outputs.append(
                    TocOutput(
                        id: note.id,
                        path: note.path,
                        toc: entries.map { entry in TocRow(section: entry.path, words: entry.words) }
                    )
                )
            } catch {
                FileHandle.standardError.write(Data("\(error)\n".utf8))
                isWhole = false
            }
        }
        
        CommandOutput().render(outputs, json: format.json) { outputs in
            var blocks: [PlainBlock] = []
            
            for (index, output) in outputs.enumerated() {
                if index > 0 { blocks.append(.blank) }
                
                blocks.append(.keyValue([("id", output.id), ("path", output.path)]))
                blocks.append(.blank)
                blocks.append(
                    output.toc.isEmpty
                        ? .text("(no sections)")
                        : .table(
                            output.toc.map { row in [row.section, String(row.words)] },
                            headers: ["section", "words"]
                        )
                )
            }
            
            return blocks
        }
        
        if !isWhole { throw ExitCode(1) }
    }
    
    private func headerPairs(_ output: Output) -> [(String, String)] {
        var pairs: [(String, String)] = [
            ("id", output.id),
            ("path", output.path),
            ("priority", output.stats.priority),
            ("hits", String(output.stats.hitCount))
        ]
        
        if let createdAt = output.stats.createdAt {
            pairs.append(("created", DayStamp().dayString(createdAt)))
        }
        
        if let editedAt = output.stats.editedAt {
            pairs.append(("edited", DayStamp().dayString(editedAt)))
        }
        
        if let sections = output.sections {
            pairs.append(("sections", sections.joined(separator: " | ")))
        }
        
        return pairs
    }
}
