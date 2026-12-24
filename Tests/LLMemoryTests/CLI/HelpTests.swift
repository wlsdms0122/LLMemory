//
//  HelpTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
import Testing

@Suite("Help Tests")
struct HelpTests {
    // MARK: - Property
    private let runner = CLIRunner()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("what the guide says every call takes, every command takes", arguments: [
        ["init"],
        ["update"],
        ["query", "list"],
        ["query", "get"],
        ["operations", "apply"],
        ["index", "build"],
        ["consolidate", "report"],
        ["genome", "list"]
    ])
    func everyCallTakesWhatTheGuideSays(command: [String]) throws {
        // Given
        let guide = runner.run(["--help"]).standardOutput
        let start = try #require(guide.range(of: "IN EVERY CALL"))
        let end = try #require(guide.range(of: "IN MOST"))
        let options = guide[start.upperBound..<end.lowerBound].matches(of: try Regex(#"(?m)^\s+(--[a-z-]+)"#))
        
        // When
        let help = runner.run(command + ["--help"]).standardOutput
        
        // Then
        #expect(options.count == 2)
        
        for option in options {
            #expect(help.contains(option.output[1].substring ?? "?"), "\(command)")
        }
    }
    
    @Test("every command and option the guide names is one the binary takes")
    func guideNamesWhatExists() throws {
        // Given
        let guide = runner.run(["--help"]).standardOutput
        let commandLine = try Regex(#"(?m)^\s+(query|operations|consolidate) ([a-z-]+)(.*)$"#)
        
        // When
        let named = guide.matches(of: commandLine).map { match in
            (
                command: [String(match.output[1].substring ?? ""), String(match.output[2].substring ?? "")],
                rest: String(match.output[3].substring ?? "")
            )
        }
        
        // Then
        #expect(named.count >= 10)
        
        for line in named {
            let help = runner.run(line.command + ["--help"])
            
            #expect(help.succeeded, "\(line.command)")
            
            for option in line.rest.matches(of: try Regex("--[a-z-]+")) {
                #expect(help.standardOutput.contains(option.output[0].substring ?? "?"), "\(line.command) \(line.rest)")
            }
        }
    }
}
