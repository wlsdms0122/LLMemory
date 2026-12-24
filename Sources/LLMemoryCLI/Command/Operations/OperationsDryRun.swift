//
//  OperationsDryRun.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct OperationsDryRun: AsyncParsableCommand {
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "dry-run",
        abstract: "Say what applying a transaction would, and change nothing.",
        discussion: """
            Applies the transaction to a copy of the brain and gives the answer
            `apply` would.
            
            EXIT STATUS
                0   it would be applied
                1   it would not
                2   missing or invalid JSON
            
            EXAMPLES
                llmemory operations dry-run --home brain.llmemory --input '<payload>'
            
            SEE ALSO
                operations apply
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    @Option(name: .long, help: "Transaction JSON. Reads stdin if omitted.")
    var input: String?
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        guard let payload = try CommandInput().readJSONText(input) else { throw ExitCode(2) }
        
        let result = await brain.operations.dryRun(
            payloadJSON: payload,
            sessionId: global.session
        )
        
        CommandOutput().render(result, json: format.json) { result in OperationsResultBlocks().blocks(of: result) }
        
        if result.status != "ok" { throw ExitCode(1) }
    }
    
    // MARK: - Private
}
