//
//  OperationsDescribe.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct OperationsDescribe: AsyncParsableCommand {
    struct Output: Encodable {
        enum CodingKeys: String, CodingKey {
            case name, summary, fields, example
            case governedBy = "governed_by"
        }
        
        // MARK: - Property
        let name: String
        let summary: String
        let fields: [OperationField]
        let example: String
        /// Absent when there is none.
        let governedBy: [GoverningNote]?
        
        // MARK: - Initializer
        // MARK: - Public
        // MARK: - Private
    }
    
    // MARK: - Property
    static let configuration = CommandConfiguration(
        commandName: "describe",
        abstract: "Show field schema and example for one op.",
        discussion: """
            Plain-text output groups fields by required/optional and prints
            an apply-ready payload. Use --json for machine-readable output;
            in that mode `example` is the bare op (wrap as
            {"ops":[<example>]} before passing to `apply`). A required field
            is refused when it is empty.
            
            Notes whose `governs` names the op come along as `governed_by`,
            once per session in a while. Read the ones that bear on what you
            are about to write.
            
            EXAMPLES
                llmemory operations describe patch_section --home brain.llmemory
                llmemory operations describe patch_section --json --home brain.llmemory
            
            SEE ALSO
                operations apply, operations vocab
            """
    )
    
    @OptionGroup var global: GlobalHomeOptions
    @OptionGroup var format: OutputFormat
    
    @Argument(help: ArgumentHelp("Op name (must appear in `operations vocab`).", valueName: "op"))
    var operation: String
    
    // MARK: - Initializer
    // MARK: - Public
    func run() async throws {
        let brain = try await Brain.open(home: global.home)
        
        guard let schema = brain.operations.operationSchema(operation) else {
            FileHandle.standardError.write(
                "unknown op: \(operation) (there are: \(brain.operations.operationNames().joined(separator: ", ")))\n"
                    .data(using: .utf8) ?? Data()
            )
            
            throw ExitCode(1)
        }
        
        let governedBy = try await brain.operations.remind(of: operation, sessionId: global.session)
        let output = Output(
            name: operation,
            summary: schema.summary,
            fields: schema.fields,
            example: schema.example,
            governedBy: governedBy.isEmpty ? nil : governedBy
        )
        
        CommandOutput().render(output, json: format.json) { output in
            var lines: [String] = ["\(output.name): \(output.summary)", ""]
            let required = output.fields.filter(\.required)
            let optional = output.fields.filter { field in !field.required }
            let nameWidth = max(
                required.map { field in field.name.displayWidth }.max() ?? 0,
                optional.map { field in field.name.displayWidth }.max() ?? 0,
                4
            )
            
            func fieldLine(_ field: OperationField) -> String {
                let padding = String(
                    repeating: " ",
                    count: max(0, nameWidth - field.name.displayWidth)
                )
                
                return "  \(field.name)\(padding)  \(field.description)"
            }
            
            if !required.isEmpty {
                lines.append("Required, and refused when empty:")
                lines.append(contentsOf: required.map(fieldLine))
            }
            
            if !optional.isEmpty {
                if !required.isEmpty { lines.append("") }
                
                lines.append("Optional:")
                lines.append(contentsOf: optional.map(fieldLine))
            }
            
            lines.append("")
            lines.append("Apply payload:")
            lines.append("  {\"ops\":[\(output.example)],\"rationale\":\"...\"}")
            
            return [.text(lines.joined(separator: "\n"))] + GoverningNoteBlocks().blocks(of: output.governedBy ?? [])
        }
    }
    
    // MARK: - Private
}
