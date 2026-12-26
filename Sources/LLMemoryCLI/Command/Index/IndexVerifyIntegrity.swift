//
//  IndexVerifyIntegrity.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct IndexVerifyIntegrity: AsyncParsableCommand {
    struct CheckOutput: Encodable {
        // MARK: - Property
        let ok: Bool
        let level: Int
        let messages: [String]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "integrity",
        abstract: "Multi-level integrity check.",
        discussion: """
            Each level includes the lower ones.
            
            LEVELS
                0   schema shape (tables/columns/indexes match code)
                1   row presence (frontmatter ↔ DB row parity)
                2   fields, citations and FTS5 in sync with the files
                3   semantic checks (link kinds, eager count)
                4   (no L4 checks — derived caches removed)
            
            EXIT STATUS
                0   OK
                1   FAIL
            
            EXAMPLES
                llmemory index verify integrity --level 2 --home brain.llmemory
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    @Option(name: .long, help: "Highest level to run (0..4, default 1).")
    var level: IntegrityLevel = .l1
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        let (ok, messages) = try await brain.index.check(level: level)
        
        CommandOutput().render(
            CheckOutput(ok: ok, level: level.rawValue, messages: messages),
            json: format.json
        ) { output in
            [.text((output.messages + [output.ok ? "OK" : "FAIL"]).joined(separator: "\n"))]
        }
        
        if !ok { throw ExitCode(1) }
    }
    
    // MARK: - Private
}
