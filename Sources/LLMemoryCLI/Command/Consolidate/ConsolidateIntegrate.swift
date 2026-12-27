//
//  ConsolidateIntegrate.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct ConsolidateIntegrate: AsyncParsableCommand {
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "integrate",
        abstract: "Non-destructive upkeep.",
        discussion: """
            LLM-free, idempotent. Safe to run frequently (e.g. hourly) and for
            recovery — it changes no note. A term that waited to be checked is
            looked for from then on, or rejected.
            Default output is plain text; --json emits the typed summary.
            
            EXAMPLES
                llmemory consolidate integrate --home brain.llmemory
                llmemory consolidate integrate --json --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        let result = try await brain.consolidate.integrate()
        
        ConsolidateSummaryOutput().emit(result.summary, json: format.json)
    }
    
    // MARK: - Private
}
