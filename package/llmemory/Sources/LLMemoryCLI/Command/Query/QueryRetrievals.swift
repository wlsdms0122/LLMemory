//
//  QueryRetrievals.swift
//  LLMemoryCLI
//
//  Created by JSilver on 12/25/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct QueryRetrievals: AsyncParsableCommand {
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "retrievals",
        abstract: "What was asked and read from a time on.",
        discussion: """
            Every search, related, neighbors and get that was recorded, in the order
            they were made. Reading them is not recorded.
            
            A question has its whole text, its conditions and the notes shown, in
            order, each `matched` or `linked`. A read has its form (whole,
            parts, budget, contents or frame) and the notes opened, with the words
            given.
            
            A note is named by the id it had then. `now` is the id it has now, or had
            last, when that is another, and `ended` is true when it was deleted,
            merged away or split up.
            
            They are kept for `record.retention_days`, 180 unless it is set.
            
            EXAMPLES
                llmemory query retrievals --since 1798000000 --json --home brain.llmemory
                llmemory query retrievals --since "$(date -v-1d +%s)" --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var recording: RecordingOptions
    @OptionGroup var format: OutputFormat
    
    @Option(name: .long, help: "The time to begin from, in seconds since 1970. 0 gives all there is.")
    var since: Double
    
    // MARK: - Initializer
    // MARK: - Public
    func validate() throws {
        guard Int(exactly: since.rounded(.down)) != nil else { throw ValidationError("--since is not a time") }
    }
    
    func run() async throws {
        let brain = try await Brain.open(home: global.home, recordsUse: recording.recordsUse)
        
        let retrievals = try await brain.query.retrievals(from: Date(timeIntervalSince1970: since))
        
        CommandOutput().render(retrievals, json: format.json) { retrievals in
            [
                .table(
                    retrievals.map { retrieval in
                        [
                            String(retrieval.at),
                            retrieval.session ?? "",
                            retrieval.kind.rawValue,
                            asked(retrieval),
                            (retrieval.shown ?? retrieval.opened ?? []).map(named).joined(separator: ", ")
                        ]
                    },
                    headers: ["at", "session", "kind", "asked", "notes"]
                )
            ]
        }
    }
    
    // MARK: - Private
    private func asked(_ retrieval: Retrieval) -> String {
        if let form = retrieval.form { return ([form.rawValue] + (retrieval.parts ?? [])).joined(separator: " ") }
        
        return retrieval.text ?? retrieval.of.map(named) ?? ""
    }
    
    private func named(_ note: Retrieval.Note) -> String {
        [note.note, note.now.map { id in "-> \(id)" }, note.ended.map { _ in "(ended)" }]
            .compactMap { part in part }
            .joined(separator: " ")
    }
}
