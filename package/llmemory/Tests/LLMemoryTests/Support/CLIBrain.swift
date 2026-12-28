//
//  CLIBrain.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit

/// A state root built through the CLI, as a user builds one: `init`, then `operations apply` for the fixtures when
/// `seeded` is true. Each instance has its own temporary directory, so no test can depend on what another left behind.
final class CLIBrain {
    // MARK: - Property
    private let runner = CLIRunner()
    
    let url: URL
    
    var path: String { url.path }
    
    var layout: BrainLayout { BrainLayout(home: url.path) }
    
    // MARK: - Initializer
    init(prefix: String = "llmemory-cli-test", seeded: Bool = true, seed: Bool = true) throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)")
        
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        
        let initialized = runner.run(seed
            ? ["init", "--home", url.path]
            : ["init", "--no-seed", "--home", url.path])
        
        guard initialized.succeeded else {
            throw TestFailure("init failed (\(initialized.exitCode)): \(initialized.standardError)")
        }
        
        if seeded { try applyFixtures() }
    }
    
    // MARK: - Public
    @discardableResult
    func run(_ arguments: [String], standardInput: String? = nil) -> CLIResult {
        runner.run(arguments + ["--home", path], standardInput: standardInput)
    }
    
    @discardableResult
    func applyOperations(_ input: String) -> CLIResult {
        run(["operations", "apply", "--input", input, "--json"])
    }
    
    func file(_ relativePath: String) -> URL {
        url.appendingPathComponent(relativePath)
    }
    
    /// Some of what the commands record is shown by none of them.
    func rows(_ sql: String) throws -> [String] {
        try Connection(path: file("data/memory.db").path).read { database in
            try String.fetchAll(database, sql: sql)
        }
    }
    
    func noteURL(id: String) -> URL {
        file(layout.relativeFile(forId: id))
    }
    
    // MARK: - Private
    private func apply(_ input: String) throws {
        let result = applyOperations(input)
        
        guard result.succeeded else {
            throw TestFailure("""
                fixture operations apply failed (\(result.exitCode))
                out: \(result.standardOutput)
                err: \(result.standardError)
                """)
        }
    }
    
    /// Two notes of one branch that share a word, an entity and a link, and a third that shares nothing with them.
    private func applyFixtures() throws {
        try apply("""
        {"ops":[
          {"op":"create_note","id":"harbor.lighthouse","title":"Lighthouse","summary":"who lights the lamp",
           "tags":["harbor"],"entities":["Keeper"],
           "content":"## Lamp\\nThe keeper lights the lamp at dusk.\\n"},
          {"op":"create_note","id":"harbor.pier","title":"Pier","summary":"where the boats are tied",
           "tags":["harbor","mooring"],"entities":["Keeper"],
           "content":"## Rope\\nA lamp hangs beside the rope.\\n"},
          {"op":"create_note","id":"orchard.apple","title":"Apple","summary":"when the fruit is picked",
           "tags":["orchard"],
           "content":"## Fruit\\nThe apple ripens late.\\n"},
          {"op":"propose_link","src":"harbor.lighthouse","dst":"harbor.pier","kind":"assoc",
           "confidence":0.8,"provenance":"test:fixture"}
        ],"rationale":"fixture"}
        """)
    }
    
    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}
