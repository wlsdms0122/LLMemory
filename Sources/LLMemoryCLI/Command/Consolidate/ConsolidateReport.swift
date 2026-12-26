//
//  ConsolidateReport.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct ConsolidateReport: AsyncParsableCommand {
    struct TagRow: Encodable {
        // MARK: - Property
        let tag: String
        let count: Int
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct ReportOutput: Encodable {
        enum CodingKeys: String, CodingKey {
            case rareTags = "rare_tags"
        }
        
        // MARK: - Property
        let rareTags: [TagRow]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "report",
        abstract: "Tag health report (plain text).",
        discussion: """
            Surfaces rare tags (<=1 use). What the id
            hierarchy looks like is `query tree`'s question, not this one — a
            branch holding one note is normal now, not a finding.
            
            EXAMPLES
                llmemory consolidate report --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        let tagReport = try await brain.consolidate.report()
        let report = ReportOutput(
            rareTags: tagReport.rare.map { entry in
                TagRow(tag: entry.tag, count: entry.count)
            }
        )
        
        CommandOutput().render(report, json: format.json) { report in
            var blocks: [PlainBlock] = []
            
            blocks.append(.section("rare tags (<=1)"))
            blocks.append(
                .table(
                    report.rareTags.map { row in [row.tag, String(row.count)] },
                    headers: ["tag", "count"]
                )
            )
            
            return blocks
        }
    }
    
    // MARK: - Private
}
