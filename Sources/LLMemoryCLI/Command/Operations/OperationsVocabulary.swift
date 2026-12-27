//
//  OperationsVocabulary.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct OperationsVocabulary: AsyncParsableCommand {
    struct Output: Encodable {
        enum CodingKeys: String, CodingKey {
            case operations = "ops"
        }
        
        // MARK: - Property
        let operations: [String]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct VerboseOperation: Encodable {
        // MARK: - Property
        let name: String
        let summary: String
        let required: [String]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    struct VerboseOutput: Encodable {
        enum CodingKeys: String, CodingKey {
            case operations = "ops"
        }
        
        // MARK: - Property
        let operations: [VerboseOperation]
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "vocab",
        abstract: "List registered op names.",
        discussion: """
            Authoritative catalog of op handlers. Use --verbose for each op's
            summary and required fields.
            
            EXAMPLES
                llmemory operations vocab --home brain.llmemory
                llmemory operations vocab --verbose --home brain.llmemory
            
            SEE ALSO
                operations describe
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    @Flag(name: .shortAndLong, help: "Include per-op summary + required fields.")
    var verbose: Bool = false
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        if verbose {
            let rows = brain.operations.operationNames().compactMap { name -> VerboseOperation? in
                guard let schema = brain.operations.operationSchema(name) else { return nil }
                
                return VerboseOperation(
                    name: name,
                    summary: schema.summary,
                    required: schema.requiredNames
                )
            }
            
            CommandOutput().render(VerboseOutput(operations: rows), json: format.json) { output in
                [
                    .table(
                        output.operations.map { operation in
                            [operation.name, operation.required.joined(separator: ","), operation.summary]
                        },
                        headers: ["op", "required", "summary"]
                    )
                ]
            }
        } else {
            CommandOutput().render(Output(operations: brain.operations.operationNames()), json: format.json) { output in
                [.text(output.operations.joined(separator: "\n"))]
            }
        }
    }
    
    // MARK: - Private
}
